import {execFileSync} from 'node:child_process';
import {readFileSync,writeFileSync,readdirSync} from 'node:fs';
import {join,dirname} from 'node:path';
import {fileURLToPath} from 'node:url';

const here=dirname(fileURLToPath(import.meta.url));
const root=join(here,'..');
const inv=JSON.parse(readFileSync(join(here,'inventory.json'),'utf8'));
const base=JSON.parse(readFileSync(join(here,'baseline.json'),'utf8'));
const settings=JSON.parse(readFileSync(join(root,'settings.json'),'utf8'));
const enabled=settings.enabledPlugins||{};

const run=(cmd,args)=>execFileSync(cmd,args,{encoding:'utf8',stdio:['ignore','pipe','pipe'],maxBuffer:64<<20}).trim();
const gh=(...a)=>run('gh',a);
const ghj=(...a)=>JSON.parse(gh('api',...a));
const raw=(repo,path)=>gh('api','-H','Accept: application/vnd.github.raw','repos/'+repo+'/contents/'+path);
const semver=s=>s.split('.').map(Number);
const cmp=(a,b)=>{const x=semver(a),y=semver(b);for(let i=0;i<3;i++)if(x[i]!==y[i])return x[i]-y[i];return 0};
const tryit=(f,fallback=null)=>{try{return f()}catch(e){return fallback}};
const fence=t=>'```text\n'+String(t).replace(/```/g,"'''").slice(0,1500)+'\n```';

function latestTag(repo,prefix){
  const out=run('git',['ls-remote','--tags','--refs','https://github.com/'+repo]);
  const re=new RegExp('^'+prefix.replace(/[.*+?^${}()|[\]\\]/g,'\\$&')+'(\\d+\\.\\d+\\.\\d+)$');
  const v=out.split('\n').map(l=>l.split('refs/tags/')[1]).map(t=>t&&(t.match(re)||[])[1]).filter(Boolean);
  return v.sort(cmp).at(-1)||null;
}
function nixVersion(file){
  const t=raw(inv.nixRepo,file);
  const m=[...t.matchAll(/version\s*=\s*"([^"]+)"/g)].at(-1)||t.match(/"version"\s*:\s*"([^"]+)"/);
  return m&&m[1];
}
function nixPrs(name){
  return tryit(()=>JSON.parse(gh('pr','list','-R',inv.nixRepo,'--state','open','--search',name,'--json','number,title,url')),[]);
}
async function jget(url){const r=await fetch(url);if(!r.ok)throw new Error(url+' '+r.status);return r}

async function resolve(c){
  const r={id:c.id,kind:c.kind,current:null,latest:null,note:'',links:[],detail:'',commits:[],status:'ok'};
  if(c.plugin)r.enabled=enabled[c.plugin]===undefined?null:enabled[c.plugin];
  try{
    if(c.kind==='tag'){
      const cur=base.plugins[c.id]?.version;r.current=cur;
      r.latest=latestTag(c.repo,c.tagPrefix);
      r.links.push('https://github.com/'+c.repo+'/releases');
      if(r.latest&&cur&&cmp(r.latest,cur)>0){
        const a=c.tagPrefix+cur,b=c.tagPrefix+r.latest;
        const cm=tryit(()=>ghj('repos/'+c.repo+'/compare/'+a+'...'+b));
        if(cm){r.note=cm.ahead_by+' commits';r.commits=cm.commits.slice(-15).map(x=>x.commit.message.split('\n')[0]);r.links.push('https://github.com/'+c.repo+'/compare/'+a+'...'+b)}
        const rel=tryit(()=>ghj('repos/'+c.repo+'/releases/tags/'+b));
        if(rel?.body)r.detail=rel.body;
        if(c.anchor)r.anchor=tryit(()=>raw(c.repo,c.anchorFile+'?ref='+b).includes(c.anchor));
      }
    }else if(c.kind==='path'){
      const pin=(base.plugins[c.id]?.sha)||base.pins[c.id];r.current=pin;
      if(!pin)throw new Error('no pin in baseline');
      const since=ghj('repos/'+c.repo+'/commits/'+pin).commit.committer.date;
      const list=ghj('repos/'+c.repo+'/commits?path='+c.path+'&since='+since+'&per_page=50');
      const isOld=x=>x.sha.startsWith(pin)||(x.commit.committer.date<=since&&tryit(()=>ghj('repos/'+c.repo+'/compare/'+x.sha+'...'+pin).status!=='diverged'&&ghj('repos/'+c.repo+'/compare/'+x.sha+'...'+pin).status!=='behind',false));
      const newer=list.filter(x=>!isOld(x));
      r.latest=newer.length?newer[0].sha.slice(0,7):pin.slice(0,7);
      r.note=newer.length+' commits touching '+c.path;
      r.commits=newer.slice(0,15).map(x=>x.sha.slice(0,7)+' '+x.commit.committer.date.slice(0,10)+' '+x.commit.message.split('\n')[0]);
      if(newer.length)r.links.push('https://github.com/'+c.repo+'/compare/'+pin+'...main');
      if(!newer.length)r.latest=r.current;
    }else if(c.kind==='nix-npm'||c.kind==='nix-gh'){
      r.current=nixVersion(c.nix);
      if(c.kind==='nix-npm'){r.latest=(await (await jget('https://registry.npmjs.org/'+c.npm+'/latest')).json()).version;r.links.push('https://www.npmjs.com/package/'+c.npm)}
      else if(c.tagPrefix){r.latest=latestTag(c.repo,c.tagPrefix);r.links.push('https://github.com/'+c.repo+'/releases')}
      else{r.latest=ghj('repos/'+c.repo+'/releases/latest').tag_name.replace(/^v/,'');r.links.push('https://github.com/'+c.repo+'/releases')}
      r.prs=nixPrs(c.id);
      if(r.latest&&r.current&&cmp(r.latest,r.current)>0&&c.kind==='nix-gh'){
        const rel=tryit(()=>ghj('repos/'+c.repo+'/releases/tags/'+(c.tagPrefix||'v')+r.latest));if(rel?.body)r.detail=rel.body;
      }
    }else if(c.kind==='claude-code'){
      r.current=nixVersion(c.nix);
      const b='https://downloads.claude.ai/claude-code-releases/';
      r.latest=(await (await jget(b+'latest')).text()).trim();
      r.note='stable channel: '+(await (await jget(b+'stable')).text()).trim();
      r.links.push('https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md');
      r.prs=nixPrs('claude-code');
      if(cmp(r.latest,r.current)>0){
        const cl=tryit(()=>raw('anthropics/claude-code','CHANGELOG.md'));
        if(cl){const lines=cl.split('\n');const i=lines.findIndex(l=>l.includes(r.current));r.detail=lines.slice(0,i>0?i:40).join('\n')}
      }
    }
  }catch(e){r.status='unverifiable';r.note=String(e.message).split('\n')[0].slice(0,160)}
  r.update=r.status==='ok'&&r.current&&r.latest&&(r.kind==='path'?r.commits.length>0:cmp(r.latest,r.current)>0);
  return r;
}

function hookTests(){
  const dir=join(root,'hooks');
  return readdirSync(dir).filter(f=>/^test-.*\.sh$/.test(f)).sort().map(f=>{
    try{execFileSync('bash',[join(dir,f)],{stdio:'pipe',timeout:120000,env:{...process.env,CLAUDE_MEM_PATCH_NO_RESTART:'1'}});return [f,'pass']}
    catch(e){return [f,'FAIL '+String(e.stdout||e.stderr||e.message).trim().split('\n').slice(-2).join(' / ').slice(0,200)]}
  });
}

const results=[];
for(const c of inv.components)results.push({c,...await resolve(c)});
const tests=hookTests();
const updates=results.filter(r=>r.update);

const L=[];
const date=new Date().toISOString().slice(0,10);
L.push('# Claude Code update audit - '+date,'');
L.push('Components checked: '+results.length+' - updates available: '+updates.length+' - unverifiable: '+results.filter(r=>r.status!=='ok').length,'');
L.push('Audit only. Nothing was installed or changed. Release notes and commit titles below are upstream text, shown unreviewed: check value and security yourself before installing.','');
const shown=results.filter(r=>r.update||r.status!=='ok');
if(!shown.length)L.push('Everything is up to date.','');
else L.push('| Component | Current | Latest | Detail | Enabled | Nix PR |','|---|---|---|---|---|---|');
for(const r of shown){
  const cur=r.current??'?',lat=r.latest??'?';
  const flag=r.status!=='ok'?'unverifiable: '+r.note:'**update** '+r.note;
  L.push('| '+[r.id,cur,lat,flag,r.enabled===null||r.enabled===undefined?'-':String(r.enabled),(r.prs||[]).map(p=>'#'+p.number).join(' ')||'-'].join(' | ')+' |');
}
L.push('');
for(const r of updates){
  L.push('## '+r.id+': '+r.current+' -> '+r.latest,'');
  if(r.c.impact)L.push('Check locally: '+r.c.impact,'');
  if(r.anchor!==undefined)L.push('claude-mem quota-patch anchor present in new bundle: **'+r.anchor+'**','');
  if(r.enabled===false)L.push('Currently disabled: keep it disabled after updating.','');
  if(r.prs?.length)L.push('Open nixos-dotfiles PRs: '+r.prs.map(p=>p.url).join(', '),'');
  if(r.links.length)L.push(r.links.map(l=>'- '+l).join('\n'),'');
  if(r.detail)L.push('Release notes (upstream, truncated):',fence(r.detail),'');
  if(r.commits.length)L.push('Recent commits:',fence(r.commits.join('\n')),'');
}
L.push('## Local checks','');
for(const [f,s] of tests)L.push('- hooks/'+f+': '+s);
L.push('','## Not checkable','');
for(const u of inv.unverifiable)L.push('- '+u);
for(const r of results.filter(r=>r.status!=='ok'))L.push('- '+r.id+': '+r.note);
L.push('','Machine-local state (what is installed, whether Nix has rebuilt) is invisible to this run. Versions marked current come from audit/baseline.json and the nixos-dotfiles main branch.');
const out=process.argv[2]||join(root,'update-audit-report.md');
writeFileSync(out,L.join('\n')+'\n');
console.log('wrote '+out+' updates='+updates.length+' failures='+tests.filter(t=>t[1]!=='pass').length);
