# ChatGPT Pro (personal) vs Pro-tier seat in ChatGPT Business

Fetched 2026-12-20. Labels: **[V]** verified on a OpenAI primary page, **[S]** secondary source only, **[N]** not found.
Caveat: pages were read through WebFetch, which returns a model-written extraction of the page, not raw text. Quotes below are the extraction's quotes. Re-check key numbers on the live page before relying on them.

## Verdict

- No product called "Pro for Business" exists. [V] The nearest equivalent is the **Premium seat** in ChatGPT Business (Business was renamed from Team on 2025-08-29). Premium is a Business seat type, "not a renamed Pro subscription". Sources: https://help.openai.com/en/articles/8792828-what-is-chatgpt-business , https://help.openai.com/en/articles/8801848-how-do-i-switch-workspaces-between-personal-workspace-and-my-chatgpt-business-workspace
- Limit structure is the same: weekly limit only, no five-hour limit, one allowance shared by ChatGPT and Codex. [V] https://help.openai.com/en/articles/20001625-understanding-chatgpt-and-codex-shared-usage-limits
- Personal Pro comes in three tiers (100, 200, 500 USD/month); Business Premium is one tier at USD 125/month (USD 100 annual). Premium has no 200/500-equivalent tier. [V]
- OpenAI publishes **no numeric weekly cap and no Pro-vs-Premium multiplier**. So "total usage" cannot be compared numerically from primary sources. [N] Any "5x" or "20x" figure is secondary only.
- Business adds: no training on data by default, SAML SSO and MFA, admin console, spend controls, pooled workspace credits. Pro has none of those. Pro adds: Pro 200/500 tiers, Ultrafast on some models, larger context windows listed on the pricing page, monthly API credits.

## Comparison table

| Item | Personal Pro | Business Premium seat | Source |
|---|---|---|---|
| Price | "from $100/month"; tiers $100, $200, $500 (EUR 103 / 229 / 510 on EU page) | $125/user/month monthly; $100/user/month billed annually | https://learn.chatgpt.com/docs/pricing , https://help.openai.com/en/articles/8792828-what-is-chatgpt-business |
| Billing | "Pro is billed monthly." No annual billing | Monthly or annual | https://help.openai.com/en/articles/9793128-what-is-chatgpt-pro |
| Minimum seats | 1 (individual) | "A new workspace needs at least 1 paid seat" (help article); pricing page says "2+ users" for the annual rate. Conflict, see gaps | https://help.openai.com/en/articles/8792536-managing-billing-and-seats-in-chatgpt-business , https://learn.chatgpt.com/docs/pricing |
| Max seats | n/a | 200 paid Standard+Premium seats per subscription (from 2026-08-24) | https://help.openai.com/en/articles/8792536-managing-billing-and-seats-in-chatgpt-business |
| Limit windows | Weekly only | Weekly only | https://help.openai.com/en/articles/20001625-understanding-chatgpt-and-codex-shared-usage-limits |
| Weekly numbers | Not published; "Pro 100 lowest, Pro 200 higher, Pro 500 highest" | Not published; "larger weekly allowance" than Standard | https://help.openai.com/en/articles/9793128-what-is-chatgpt-pro , https://help.openai.com/en/articles/12003714-chatgpt-business-models-and-limits |
| Pool | Per person | Per seat; credits pooled at workspace | https://help.openai.com/en/articles/20001155-managing-credits-and-spend-controls-in-chatgpt-business |
| Overage | Personal credits (Plus and Pro) | Workspace credits, owner buys, subject to spending limit | https://help.openai.com/en/articles/20001625-understanding-chatgpt-and-codex-shared-usage-limits |
| Ultrafast | Pro 100 none; Pro 200 GPT-6.2 Sol Work; Pro 500 more models | Not stated for Premium | https://help.openai.com/en/articles/9793128-what-is-chatgpt-pro |
| Skydive (credits/min) | Default 50 (all Pro); Fastest 500 (Pro 500 only) | Default 50 (Premium seat) | https://help.openai.com/en/articles/12642688-chatgpt-rate-card-for-plus-pro-and-business |
| Context window | Instant 128K total; Reasoning 400K total | Not stated | https://chatgpt.com/pricing |
| Training on data | Opt-out available; may train by default | "OpenAI does not train on your workspace data." | https://learn.chatgpt.com/docs/pricing , https://help.openai.com/en/articles/8801848-how-do-i-switch-workspaces-between-personal-workspace-and-my-chatgpt-business-workspace |
| SAML SSO, MFA | Not available | Available | https://learn.chatgpt.com/docs/pricing |
| Compliance API, audit logs, SCIM, EKM, residency | No | Enterprise/Edu only, not Business | https://learn.chatgpt.com/docs/pricing |
| Monthly API credits | EUR 103 / 229 / 510 matching tier, "subject to change or discontinuation" | Not stated | https://chatgpt.com/pricing |

## Total usage

- **Primary sources give no numbers.** "The percentage left doesn't translate to a fixed number of images, reports, messages, or minutes of Voice." Usage is metered in tokens. [V] https://help.openai.com/en/articles/20001625-understanding-chatgpt-and-codex-shared-usage-limits
- Pro pricing page: "More weekly usage than Plus"; no multiple. [V] https://chatgpt.com/pricing
- Premium vs Standard: "a larger weekly allowance and no five-hour limit". [V] https://help.openai.com/en/articles/12003714-chatgpt-business-models-and-limits . "5x" Premium over Standard appears only in third-party coverage, and one source says OpenAI replaced it with "higher usage" on 2026-10-29. [S] e.g. https://www.layer3labs.io/comparisons/chatgpt-pro-vs-business
- Pro 100 vs Premium ($100 both on annual): a third-party source says Premium has the same Codex estimates as "Pro 5x". [S] Not confirmed.
- Pro help article: "The October change doubled the Work and Codex allowance on Pro 100 and Pro 500." [V] https://help.openai.com/en/articles/9793128-what-is-chatgpt-pro
- Instant text chats: unlimited, subject to abuse safeguards, on all of these plans, and not metered. Higher reasoning, image generation, Voice, and deep research draw on the shared allowance. [V] https://help.openai.com/en/articles/20001733 , https://help.openai.com/en/articles/12003714-chatgpt-business-models-and-limits
- Business Standard seats get "limited GPT-6 Astra usage"; Premium seats "can use their full included allowance for GPT-6 Astra". [V] same Business models page.
- The highest reasoning level is called "Pro" in ChatGPT and "Ultra" in Codex. [V] https://help.openai.com/en/articles/20001733
- Deep research: "can use your shared allowance even on Instant." No count per plan. Credit rate (Enterprise/Edu rate card only): 50 credits per task. [V] https://help.openai.com/en/articles/11481834-chatgpt-rate-card
- Agent mode, video, voice caps per plan: not published. Voice paid with credits: 1.25 credits/min (desktop). Audio = 20 input tokens/second; no separate video fee. [V] https://help.openai.com/en/articles/12642688-chatgpt-rate-card-for-plus-pro-and-business
- Promotion: Standard and Premium seats in workspaces created 2026-11-23 to 2026-12-07 get double weekly usage through 2026-12-31. Fast mode counts at Standard rate for Business seats through 2026-12-31. [V] https://help.openai.com/en/articles/12003714-chatgpt-business-models-and-limits
- Speed multipliers (Pro 500, GPT-6 Astra and GPT-6.1 Sol Ultrafast): 8x included allowance, 6x with purchased credits. Fast generally 2x credit rate on personal plans. [V] https://help.openai.com/en/articles/12642688-chatgpt-rate-card-for-plus-pro-and-business

## Codex

- Codex (CLI, IDE, web, cloud) draws on the same shared allowance as ChatGPT on Pro and on Standard and Premium Business seats. [V] https://help.openai.com/en/articles/11369540-using-codex-with-your-chatgpt-plan
- Pro and Business Premium: "only a weekly limit applies". Plus and Business Standard: five-hour and weekly. [V] same page.
- Plus and Standard 5-hour local-message ranges (verbatim): GPT-6.3 Astra 18-150; GPT-6.2 Astra 6-50; GPT-6.2 Sol 17-180; GPT-6 Astra 5-45; GPT-6.1 Sol 15-160; GPT-6.1 Terra 35-285; GPT-6 Sol 15-150; GPT-6 Luna 350-3,000. "Pro: no five-hour limit currently." "Weekly limits may also apply" with no numbers. [V] https://learn.chatgpt.com/docs/pricing . The rate card says these estimates do not apply to Pro or Premium. [V] https://help.openai.com/en/articles/12642688-chatgpt-rate-card-for-plus-pro-and-business
- Image generation in Codex uses 3-5x the allowance of a similar turn. [V] https://learn.chatgpt.com/docs/pricing
- Credit rates per 1M tokens (input / cached / output): GPT-6.2 Sol 50 / 2.5 / 250; GPT-6.3 Astra and GPT-6.2 Astra 200 / 10 / 1,000; GPT-6 Astra 250 / 25 / 1,250; GPT-6 Luna 2.5 / 0.25 / 12.5. No cache-write charge. Typical GPT-6.2 Sol task "2-15 credits". [V] https://learn.chatgpt.com/docs/pricing
- USD pay-as-you-go (Standard speed, per 1M): GPT-6.2 Sol $2 / $0.10 / $10; GPT-6.3 and 6.2 Astra $8 / $0.40 / $40. [V] https://learn.chatgpt.com/docs/pricing
- Overage: Pro buys personal credits; credits expire 12 months after purchase (180 days for Japan purchases after 2026-11-13); non-refundable. Business: workspace credits, owner only, auto-reload, per-seat-type or per-user monthly limits, default no monthly limit. [V] https://help.openai.com/en/articles/12642688-chatgpt-rate-card-for-plus-pro-and-business , https://help.openai.com/en/articles/20001155-managing-credits-and-spend-controls-in-chatgpt-business
- Seat-based, not pooled: each Business seat has its own included allowance, separate from the workspace credit balance. [V] managing-credits article above.
- Legacy Codex-only Business seats exist only for workspaces that had one before 2026-06-24. They use workspace credits from the first request. [V] https://help.openai.com/en/articles/8792828-what-is-chatgpt-business
- Official Pro-vs-Premium Codex multiplier: not found. [N]
- Averages: "about $100-$200 per developer per month" for Enterprise/Edu credit-based Codex. [V] https://help.openai.com/en/articles/11481834-chatgpt-rate-card

## Context windows and models

Table on https://chatgpt.com/pricing (EUR page): Instant total 54K for Plus, 128K for Pro; Reasoning total 256K for Plus, 400K for Pro; Instant input max about 250 pages and Reasoning about 680 pages on Pro. [V] The extraction flagged the table layout as ambiguous. Business context windows: not stated. [N]
Model access: Business help lists GPT-6.3 Astra, 6.2 Astra, 6.2 Sol, 6 Astra, 6.1 Sol, 6.1 Terra, 6 Sol, 6 Luna, 5.6 Sol/Terra/Luna. [V] https://help.openai.com/en/articles/12003714-chatgpt-business-models-and-limits

## Data, admin, compliance

- Pro: content may train models unless turned off in data controls. [V] https://help.openai.com/en/articles/11369540-using-codex-with-your-chatgpt-plan
- Business: "Business data is excluded from training by default and is encrypted in transit and at rest." Each user has own chat and Codex history; admins cannot see all private chats by default. [V] https://help.openai.com/en/articles/8798634-managing-data-sharing-and-privacy-in-chatgpt-business
- Business self-serve does not offer: invoice billing, purchase orders, wire/ACH, Zero Data Retention, BAAs. Shared-link disable is Enterprise only. [V] https://help.openai.com/en/articles/8792828-what-is-chatgpt-business , 8798634 above.
- Business admin: centralized billing, roles, usage visibility, spend controls, Admin Console, seat mix. SAML SSO and MFA. Connectors and plugins on both. [V] https://learn.chatgpt.com/docs/pricing
- Business retention periods: not found. [N]

## Holding both

- Allowed: "A Business Premium seat doesn't replace or cancel your personal Pro subscription." Joining Business does not copy history; switch workspaces via the switcher; replies go to the active workspace. [V] https://help.openai.com/en/articles/8801848-how-do-i-switch-workspaces-between-personal-workspace-and-my-chatgpt-business-workspace
- Copying chats to Business: "Your paid personal subscription stays active and renews until you cancel it." [V] https://help.openai.com/en/articles/8801890-migrating-your-personal-workspace-to-chatgpt-business-or-enterprise
- Merging (earlier Business merge): personal subscription cancelled, unused portion refunded except mobile app store purchases. The page text conflicts across versions on merge effects. [V, ambiguous]
- Allowance and credits are separate: personal credits apply only in the personal workspace; personal purchases do not raise a workspace spending limit; wallets do not move on switching. [V] https://help.openai.com/en/articles/12642688-chatgpt-rate-card-for-plus-pro-and-business , 8792536 above.
- Account sharing is not allowed by the Terms of Use. [V] https://help.openai.com/en/articles/9793128-what-is-chatgpt-pro
- Heavy coding use: stacking both gives two separate allowances on one login; use the switcher to pick which one is billed. No documented cap against that. Whether this passes OpenAI's multi-account policy: not checked. [N]

## Gaps

- Numeric weekly caps, Pro-vs-Premium and Pro-vs-Plus multipliers: [N]
- Pro per-feature counts (deep research, agent, image, video, voice): [N]
- Business context windows, Business retention periods: [N]
- Minimum seats conflict: help article says 1, pricing page says "2+ users" for the annual rate. Unresolved.
- Context window table layout ambiguous in extraction.
- Pro 100 as "5x" and Pro 200 as "20x" labels: [S] only.
- USD vs EUR: Pro help article and chatgpt.com/pricing returned EUR; learn.chatgpt.com returned USD.

## Astra access and "GPT-6 Pro" (added 2026-12-20, second pass)

Sources: https://help.openai.com/en/articles/20001354-choosing-a-model-in-chatgpt (A), https://help.openai.com/en/articles/20001733 (B), https://help.openai.com/en/articles/12003714-chatgpt-business-models-and-limits (C), https://help.openai.com/en/articles/9793128-what-is-chatgpt-pro (D), https://learn.chatgpt.com/docs/pricing (E), https://learn.chatgpt.com/docs/models (F), https://developers.openai.com/api/docs/guides/model-selection (G). Same caveat: read through WebFetch extractions.

### What "GPT-6 Pro" is

- "GPT-6 Pro, powered by GPT-6 Astra". "ChatGPT Pro is a subscription. GPT-6 Pro is a model." [V] (A)
- Reached by choosing GPT-6 in the model menu and moving the slider to Pro. [V] (D)
- It runs on GPT-6 Astra, the first Astra generation, not on GPT-6.3 Astra. [V] (A)
- With Default selected, the Pro slider position "uses GPT-6.3 Astra at its highest reasoning level". In Codex the same level is called Ultra. [V] (D, B)
- OpenAI publishes no capability comparison of GPT-6 Pro against GPT-6.3 Astra. [N]
- Inference, not an OpenAI statement: GPT-6 Pro is the older Astra at top reasoning effort, so it is not a model tier above GPT-6.3 Astra. The newer route to the same reasoning level is Default slider at Pro (ChatGPT) or GPT-6.3 Astra at Ultra (Codex).
- "Using Astra in Work or Codex doesn't count as a Pro message in Chat." [V] (A)

### Access by plan

| Plan or seat | GPT-6.3 Astra | Reasoning levels on Astra | GPT-6 Pro / Pro level | Limit windows | Source |
|---|---|---|---|---|---|
| Free, Go | No (GPT-6 Luna only) | n/a | No | n/a | (E) |
| Plus | Yes, in Work and Codex | Light, Medium on the slider; Codex up to Max | "Plus doesn't include Pro models in Chat." No Ultra | Five-hour and weekly | (A, B, F) |
| Pro 100 / 200 / 500 | Yes | Light, Medium, Pro on the slider; Codex Max and Ultra | Yes | Weekly only | (A, B, D) |
| Business Standard | Yes | Light, Medium | Pro on the slider "uses the allowance for your seat" on eligible self-serve workspaces; "limited usage of GPT-6 Astra" | Five-hour and weekly | (A, C) |
| Business Premium | Yes | Light, Medium, Extra High | Same, with "full included allowance for GPT-6 Astra" | Weekly only | (A, C) |

- "Eligible Plus, Pro, Business, Enterprise and Edu accounts can use GPT-6.3 Astra." [V] (A)
- "Eligible workspaces can include Pro models without a personal Pro subscription." [V] (A)
- Whether a Business seat gets Ultra in Codex: not stated. [N] "Options on Business plans can vary." (B)

### Astra usage

- GPT-6.3 Astra gives "about 3x as much included usage" as GPT-6.2 Astra at Standard speed on Plus, Pro, Business Standard and Business Premium. [V] (A, C)
- Plus and Business Standard estimates are identical, local messages per five hours: GPT-6.3 Astra 18-150, GPT-6.2 Astra 6-50, GPT-6 Astra 5-45. [V] (E, C)
- Pro and Business Premium: no Astra counts published; weekly allowance only. [N]
- Credit rate per 1M tokens (input / cached / output): GPT-6.3 Astra and GPT-6.2 Astra 200 / 10 / 1,000; GPT-6 Astra 250 / 25 / 1,250; GPT-6.2 Sol 50 / 2.5 / 250. Astra input costs 4x Sol. [V] (E)
- Speed multipliers: Fast on GPT-6.3 Astra 2x; Ultrafast on GPT-6.2 Astra 6x, on GPT-6 Astra and GPT-6.1 Sol 8x. GPT-6.3 Astra has no Ultrafast. [V] (E, D)
- Codex context windows: default 272,000 tokens for GPT-6.3 Astra, 500,000 for GPT-6.2 Sol, model_context_window up to 872,000 for either. [V] (F)
- Model order by fit in OpenAI's selection guide: Astra, Sol, Terra, Luna. [V] (G)
