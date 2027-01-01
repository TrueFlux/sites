TrueFlux Sites
==============

This repo holds everything the TrueFlux static sites share:

  - the production Caddy config for the static server — on push to
    `master`, CI deploys it and reloads Caddy
  - the tooling each Zola site pulls in as its `caddy/` submodule — dev and
    deploy scripts, the CI deploy workflow, and shared template partials

Each site's own README only covers what's specific to that site, and links
here for the rest.

  - [Working on a site](#working-on-a-site) — setup, serving locally, deploying
  - [Adding a new site](#adding-a-new-site)
  - [How it works](#how-it-works)

## Working on a site

### Dependencies

  - [Zola](https://getzola.org) **0.22.1** to build the site. Not 0.23 —
    that moved to Tera 2, which drops the macro/import syntax the sites'
    templates use, so `brew install zola` (now 0.23) won't build them.
    Install the 0.22.1 release binary somewhere on your `PATH`:

    ```sh
    mkdir -p ~/bin
    curl -sSfL https://github.com/getzola/zola/releases/download/v0.22.1/zola-v0.22.1-aarch64-apple-darwin.tar.gz | tar xz -C ~/bin
    ```

    (`x86_64-apple-darwin` on Intel Macs.) If you already have 0.22.1 from
    Homebrew, `brew pin zola` stops it being upgraded.
  - [Caddy](https://caddyserver.com), which serves the site even in
    development. Any Caddy from v2.6.2 runs the dev config; only the
    production server needs the DNS plugin (see
    [The production server](#the-production-server)).
  - [Rsync](https://rsync.samba.org) v3.1+, only for deploying manually with
    `bin/deploy` (it uses `--chown` and numeric `--chmod` modes; macOS ships
    2.6.9).
  - [Git LFS](https://git-lfs.com), only for sites that use it (their README
    says so). Run `git lfs install` once in the repo after cloning.

```sh
brew install caddy rsync
```

Clone with the submodule, or initialise it in an existing clone:

```sh
git clone --recurse-submodules <repo>
git submodule update --init -- caddy
```

### Serving locally

From the site's root:

```sh
bin/dev
```

builds the site and serves it at `http://localhost:3000` — no `/etc/hosts`
entry or `caddy trust` step needed. Pass a different `host:port` if 3000 is
taken (`bin/dev localhost:4000`).

`bin/dev` only builds once at startup. Caddy keeps serving, so rebuild after
changes with:

```sh
zola build --base-url http://localhost:3000
```

Match the `host:port` you're serving on, and keep the `http://` — without
the scheme, `resize_image` and multilingual URLs come out malformed.

### Deploying

Push to the site's default branch. GitHub Actions builds the site and
deploys it to the domain in `zola.toml`'s `base_url`.

To deploy by hand instead (needs the `deploy` user's SSH key loaded in your
SSH agent):

```sh
zola build  # with the production base_url from zola.toml
bin/deploy  # rsyncs public/ to the server with the right permissions
```

### Shared templates

The parts every site needs to get right live in `templates/shared/`, which
each site links in as `templates/shared` (see
[Adding a new site](#adding-a-new-site)). Each site keeps its own design;
these only cover what has to work the same everywhere, so a fix here
reaches every site.

| Partial | What it does | Use it |
|---|---|---|
| `head.html` | Title, description, canonical URL, noindex, hreflang links, sharing tags, structured data and Google Analytics | `{% include "shared/head.html" %}` in `<head>` |
| `schema.html` | schema.org structured data for the site's organisation, built from `zola.toml` | `head.html` includes it when `schema_type` is set |
| `faq_schema.html` | schema.org FAQ structured data for a page, from the questions in its front matter | `head.html` includes it when the page lists `[[extra.faq]]`; the page's template shows the same list |
| `contact_form.html` | The contact form, with Turnstile | `{% import "shared/contact_form.html" as contact_form %}`, then `{{ contact_form::form(token=config.extra.contact_form_token) }}` |
| `call_bar.html` | Call and WhatsApp buttons | `{% include "shared/call_bar.html" %}` |
| `whatsapp_button.html` | A WhatsApp button for anywhere else, such as the header or hero. Use it rather than writing a `wa.me` link, so the one setting turns them all off (see [WhatsApp](#whatsapp)) | `{% include "shared/whatsapp_button.html" %}` |
| `whatsapp_chat.html` | A panel that WhatsApp buttons open: the visitor picks a service, writes a message and adds a postcode, then WhatsApp opens with it typed in | `{% include "shared/whatsapp_chat.html" %}` after `call_bar.html` and any `whatsapp_button.html` |
| `social_links.html` | Links to the business's Facebook, Instagram, TikTok, YouTube and X profiles, from `same_as`, as a row of icons that wraps. It hides the links' labels itself, keeping them for screen readers, or shows them beside the icons with `social_links_labels = true`. Colours, button shapes and sizes, and hover and focus states are the site's | `{% include "shared/social_links.html" %}`, usually in the footer |
| `google_reviews.html` | The business's Google rating and reviews, loaded live from the Places API with Google's attribution, and a "Leave a review" button. With no reviews yet, it says so and invites the first; if Google can't be reached, it links to the business on Google Maps | `{% include "shared/google_reviews.html" %}` |
| `review_links.html` | Links to the business's reviews on Trustpilot, Checkatrade, MyBuilder, Rated People, Which? Trusted Traders and Yell, from `same_as`. Links only: those sites don't allow copying their reviews | `{% include "shared/review_links.html" %}` |
| `google_map.html` | A Google map of the business from its place id, loaded only when the visitor taps "Show map" (no cookies until then) | `{% include "shared/google_map.html" %}` |
| `demo_banner.html` | The "Demo for … by TrueFlux" banner, fixed to the top of a demo, with a button to get in touch if `contact_url` is set and one to remove it if `removal_url` is, and a faint DEMO stamp over every page, on screen and in print | `{% include "shared/demo_banner.html" %}` first thing in `<body>` |
| `privacy.html` | The text of the site's privacy policy, covering the shared features it uses | `{% include "shared/privacy.html" %}` in the privacy page's template (see [Privacy policy](#privacy-policy)) |
| `pricing.html` | The body of a pricing page: how the business prices, a price list of its usual jobs, its terms, how to pay, FAQs, and buttons to call or get a quote | `{% include "shared/pricing.html" %}` in the pricing page's template (see [Pricing page](#pricing-page)) |
| `privacy_link.html` | A link to the privacy policy | `{% include "shared/privacy_link.html" %}` in every page's footer |
| `tracking.html` | Counts call and WhatsApp taps and form submissions in Google Analytics | `{% include "shared/tracking.html" %}` before `</body>` |
| `icons/` | Phone, WhatsApp, mail, bin and social media icons | `{% include "shared/icons/phone.html" %}` |
| `sitemap.xml`, `robots.txt` | A sitemap without the noindex pages, and a `robots.txt` pointing at it | Linked in as the site's own |
| `turnstile.html`, `google_analytics.html` | The Turnstile widget and the Analytics tag, used by the partials above | |

Each partial's comment documents its options. They read the site's
details from `zola.toml`. If a required one is missing, the build fails and
says which, rather than falling back to a default.

| Key | Needed | What |
|---|---|---|
| `title` | Required | The title for pages without their own |
| `description` | Required | The description for pages without their own |
| `[extra] site_name` | Required | Added to page titles that don't include it |
| `[extra] og_image` | Required, unless the template sets `og_image` | The 1200×630 share image, a path in `static/`. The build fails if the file doesn't exist. A template can instead set `og_image` to an image's URL before including `head.html`, e.g. one made with `resize_image` |
| `[extra] contact_form_token` | Required for the contact form | From the site's contact form in TrueFlux's admin |
| `[extra] phone` | Required for the call bar | Phone number, in E.164 (`+44...`); also added to the structured data |
| `[extra] demo` | Optional | `true` while the site is a demo: the banner and DEMO stamp show, the contact form says enquiries go to TrueFlux, and every page is kept out of search results and the sitemap. Going live is removing it, and the deploy then fails while any page still says `[to confirm]` (see [Privacy policy](#privacy-policy) and [Pricing page](#pricing-page)) |
| `[extra] removal_url` | Optional | On a demo, the business's private link for having it taken down, which the banner shows as "Remove demo" ("Remove" on phones). The demo builder sets it. Nothing shows without it, or without `demo = true`; remove both when going live |
| `[extra] contact_url` | Optional | On a demo, the link to TrueFlux's contact page, already encoded for a URL, which the banner shows as "Get in touch". The demo builder sets it. Nothing shows without it, or without `demo = true`; remove it when going live |
| `[extra] ga_measurement_id` | Optional | Google Analytics; only loaded by `zola build` |
| `[extra] schema_type` | Optional | The schema.org type, e.g. `Plumber`, `NGO`, `OnlineStore`. No structured data without it |
| `[extra] email`, `areas`, `street_address`, `locality`, `postcode`, `country`, `languages`, `same_as`, `services`, `price_range`, `opening_hours` | Optional | Added to the structured data when set (see `schema.html`). `country` is a two-letter code, for a business outside the UK. `same_as` is the business's profile addresses, which `social_links.html` and `review_links.html` also show |
| `[extra] google_place_id`, `google_reviews_key` | Required for Google reviews | The business's Google place id, and a browser key for the Places API (New), restricted to the sites' addresses. Google's terms don't allow copying reviews or ratings into the site, so the partial loads them live |
| `[extra] google_maps_key` | Optional | A browser key with the Maps Embed API enabled, for `google_map.html`. Without it the map uses `google_reviews_key`, so enable the Maps Embed API on that key |
| `[extra] show_whatsapp` | Optional, `true` by default | Shows every WhatsApp button, the message panel and the privacy policy's WhatsApp wording. `false` turns them all off (see [WhatsApp](#whatsapp)) |
| `[extra] mobile` | Required unless `show_whatsapp = false` | The business's mobile number, in E.164 (`+447...`, with no spaces), which the WhatsApp links use. Separate from `phone`, which can be a landline |
| `[extra] whatsapp_message` | Optional | The text a WhatsApp message starts with |
| `[extra.privacy] address`, `ico_registration`, `enquiries_kept` | Required for the privacy policy to go live | What only the business can tell us (see [Privacy policy](#privacy-policy)) |

A page's front matter can list its FAQs, which `head.html` adds as
structured data. Show the same list in the page's template, so the two
always match:

```toml
[[extra.faq]]
question = "Do you cover Bexley?"
answer = "Yes, we cover Bexley and the rest of the DA postcodes."
```

Pages with `noindex = true` under `[extra]` in their front matter, and the
404 page, are kept out of search results and the sitemap. Mark a site's
thank-you and error pages that way.

#### Stylesheets and scripts

Link the site's own CSS and JavaScript with `cachebust=true`, in its base
template:

```jinja
<link rel=stylesheet href="{{ get_url(path='site.css', cachebust=true) | safe }}">
<script src="{{ get_url(path='site.js', cachebust=true) | safe }}" defer></script>
```

Zola then adds a hash of the file to its address (`site.css?h=...`), which
changes whenever the file does, so browsers can keep it for a year and still
get a new one as soon as it's deployed. Without it, they keep the file for a
day, and a visitor can have yesterday's CSS with today's page (see
[Caching](#caching)).

Fonts are always kept for a year. If one changes, give its file a new name.

#### Contact forms

The form posts to `https://trueflux.agency/api/contact_form` (TrueFlux's
`Api::ContactFormController`), which emails the enquiry on.

  - Its `token` comes from the site's contact form in TrueFlux's admin (or
    the agent API), which also sets who enquiries are emailed to. After
    submitting, the visitor is sent to the site's `/thank-you` or `/error`
    page. An unknown token is rejected.
  - The macro fixes the field names, limits, endpoint and Turnstile widget,
    which the endpoint depends on. Its labels, button text and class can be
    changed, e.g. for another language, and `labels=false` shows the labels
    as placeholders instead.
  - It's a macro rather than an include because Tera only lets an include
    use macros imported by the page itself.
  - The Turnstile widget only renders on domains listed in its Cloudflare
    dashboard config, so a new site's domain needs adding there.

#### WhatsApp

WhatsApp shows by default, on the business's mobile number. Two settings
under `[extra]` in `zola.toml` decide it, and nothing else does:

| `show_whatsapp` | `mobile` | |
|---|---|---|
| `true`, or not set | In E.164 (`+447...`) | WhatsApp shows, and its links use `mobile` |
| `true`, or not set | Not set, or in another format, such as `07700 900123` | The build fails, asking for one or the other |
| `false` | Either | No WhatsApp anywhere |

**Before a site goes live, the owner must confirm that the number has a
WhatsApp account.** A mobile number doesn't mean it has one. If it doesn't,
set `show_whatsapp = false`. On a demo, a note in the message panel says
we'll ask; it goes when `demo = true` is removed.

**Updating an existing site:** the old `whatsapp` setting (and
`whatsapp_note`) no longer does anything. Once a site's `caddy` submodule is
updated, a site using the call bar, the message panel or the privacy policy
fails to build until it has `mobile`, in E.164, or `show_whatsapp = false`.
Replace any `wa.me` links written by hand with `shared/whatsapp_button.html`.

#### Privacy policy

Every site needs a privacy policy, linked from the footer of every page.
`shared/privacy.html` writes it from `zola.toml`: who the business is, what
it collects, who else handles it, how long it's kept, cookies, and the
visitor's rights. The contact form, Google reviews, the map and Google
Analytics are each covered only if they're set up, and WhatsApp unless
`show_whatsapp = false`. **It's placeholder text, not legal advice: the
business has to check it before the site goes live.**

Add `content/privacy.md`:

```toml
+++
title = "Privacy policy"
description = "What we do with your information when you visit this website or contact us."
template = "privacy.html"
+++
```

and `templates/privacy.html`, with the site's own base template, block and
layout:

```jinja
{% extends "base.html" %}
{% block content %}
<h1>{{ page.title }}</h1>
{% include "shared/privacy.html" %}
{% endblock content %}
```

then `{% include "shared/privacy_link.html" %}` in the footer.

  - What we can't know shows as a highlighted `[to confirm]`. Once the
    business has told us, set it at the end of `zola.toml`:

    ```toml
    [extra.privacy]
    address = "1 High Street, Anytown, AB1 2CD"
    ico_registration = "ZA000000"  # or false, if they don't have to register
    enquiries_kept = "12 months after we last hear from you"
    ```

  - On a demo, a note at the top says it's a placeholder. Once `demo = true`
    is removed, `bin/deploy` fails while any page still says `[to confirm]`.
  - The template goes by which settings are there. If the site has the
    Google keys but no map, put `{% set privacy_map = false %}` before the
    include (or `privacy_reviews`, if it has no reviews).
  - If the site loads anything else from another company, or sets cookies of
    its own, add that to the page.

#### Pricing page

`shared/pricing.html` writes a pricing page from its front matter. Only use
prices and terms the business has published or given us. Leave out what we
don't know, and the page shows a highlighted `[to confirm]` in its place.

Add `content/pricing.md` (these prices and terms are made up, to show the
format):

```toml
+++
title = "Pricing"
description = "What our usual jobs cost, and how we work out a price."
template = "pricing.html"

[extra.pricing]
how = "We charge for the time a job takes. Quotes are free."
vat = "included"  # or "added", for prices plus VAT, or "none", if they aren't VAT registered
payment_methods = ["Bank transfer", "Card"]
payment_due = "When the job is finished"

[[extra.pricing.jobs]]
name = "Tap replacement"
price = "From £10"
included = "Fitting and testing"
not_included = "The new tap"

[[extra.pricing.jobs]]
name = "Boiler replacement, like for like"
warranty = "[length to confirm]"

[[extra.pricing.terms]]
name = "Minimum charge"
text = "One hour"

[[extra.pricing.terms]]
name = "If we can't get in"

[[extra.faq]]
question = "Do you charge a call-out fee?"
answer = "[call-out fee to confirm]"
+++
```

and `templates/pricing.html`, with the site's own base template, block and
layout:

```jinja
{% extends "base.html" %}
{% block content %}
<h1>{{ page.title }}</h1>
{% include "shared/pricing.html" %}
{% endblock content %}
```

  - Without `how`, `vat`, `payment_methods`, `payment_due`, a job's `price`
    or a term's `text`, the page says `[to confirm]` there. Any other text can
    say it too, or name what's missing, as above. End it with
    `to confirm]`, so that it's highlighted and the deploy finds it.
  - `price` is what the business says, word for word, but without the VAT,
    which is added beside every price from `vat`. If one job's price is on a
    different basis from the rest, give that job its own `vat`.
  - On a demo, a note at the top says what's still to be confirmed, while
    anything is. Once `demo = true` is removed, `bin/deploy` fails until it's
    all been filled in.
  - "Get a quote" links to `content/contact.md`. To link somewhere else, put
    `{% set pricing_quote_url = "#enquiry" %}` before the include.
  - The page's FAQs show on it, and `head.html` adds them as structured data,
    so don't show them again in the site's template.
  - The site's stylesheet decides how it looks. The template only lays it out,
    and any rule of the site's overrides that. Its comment lists the options.

### Changing shared tooling

Make the change here and push it, then bump each site's submodule to pick it
up:

```sh
git -C caddy pull origin master
git add caddy
```

The CI workflow is the exception — sites call it at `@master`, so changes to
it apply on each site's next deploy without a bump.

## Adding a new site

There's nothing to set up on the server. Caddy serves any directory in
`/usr/share/caddy` named after a host, and deploys create it.

  - **A demo:** set `base_url` to `https://<name>.trueflux.agency`. The
    wildcard DNS record already covers it, and Caddy gets its certificate
    on the first visit.
    With `demo = true` in `zola.toml`, the deploy adds a `_demo` file, and
    the server only shows the site to visitors with its access code (see
    `snippets/common/demo-access/Caddyfile`). The demo builder also adds
    `static/_access/<code>`, with the code from TrueFlux's admin; without
    it, everyone gets the "Enter your code" page. Real sites never set
    `demo = true`, so they're never checked.
  - **A client's domain:** point its DNS at the server (a `CNAME` to
    `static.trueflux.agency`, or an `A` record to `168.144.9.109` for an apex
    domain), and set `base_url` to it. Caddy gets a certificate on the first
    visit after the first deploy. Point `www.` at the server too and it
    redirects to the bare domain.

In the site's repo:

1. Add this repo as the `caddy` submodule, and symlink in the shared scripts
   and partials:

   ```sh
   git submodule add ../sites.git caddy
   ln -s ../caddy/bin/dev bin/dev
   ln -s ../caddy/bin/deploy-site bin/deploy
   ln -s ../caddy/templates/shared templates/shared
   ln -s shared/sitemap.xml templates/sitemap.xml
   ln -s shared/robots.txt templates/robots.txt
   ```

2. Set `base_url` in `zola.toml` to the site's own domain — it's where
   `bin/deploy` deploys to, so it can't be shared with another site.

3. Add `.github/workflows/deploy.yml`:

   ```yaml
   name: Deploy site

   on:
     push:
       branches: ['master']

   jobs:
     deploy:
       uses: TrueFlux/sites/.github/workflows/deploy-zola-site.yml@master
       secrets: inherit
   ```

   There's no secret to add: `secrets: inherit` passes on the TrueFlux
   organisation's `DEPLOY_SSH_PRIVATE_KEY` secret, the `deploy` user's
   private key, which the shared workflow deploys with. If the secret is
   limited to selected repositories, add the new repo to its list.

4. Use the same `.gitignore` as the other sites (Git won't follow a
   symlinked one):

   ```
   /public
   /static/processed_images
   .DS_Store
   ```

## How it works

```
Caddyfile                          # Production Caddyfile — serves every site from its directory
snippets/common/trueflux-static/   # Shared server config (file_server, clean URLs, error handling, compression)
snippets/common/demo-access/       # Only shows a demo to visitors with its access code
snippets/common/asset-cache/       # How long browsers keep each kind of file
bin/deploy                         # Deploys this repo's Caddy config to the server
bin/dev                            # Sites' local dev script
Caddyfile.dev                      # Local dev config bin/dev serves sites with
bin/deploy-site                    # Sites' deploy script
templates/shared/                  # Zola partials every site shares (head, structured data, contact form, tracking)
.github/workflows/deploy-zola-site.yml  # Reusable CI deploy workflow sites call
.github/known_hosts                # The static server's SSH host key
```

### The production server

Every site lives in `/usr/share/caddy/<host>`, so the `Caddyfile` never
changes when a site is added. It has three parts:

  - `*.trueflux.agency` serves demos, with `*.trueflux.agency` in DNS as a
    `CNAME` to `static.trueflux.agency`. A name with no directory gets no
    certificate, so the connection fails (a 404, once demos use the wildcard
    certificate).
  - A catch-all `https://` block serves client domains.
  - A check on `127.0.0.1:5555` answers 200 if there's a directory for the
    domain (or for it without `www.`), and 404 otherwise. Caddy asks it
    before getting any certificate on demand, so it never issues one for a
    domain we don't host.

Certificates are issued on demand, the first time each name is visited.
For demos that's a stopgap: every certificate appears in public
certificate logs, so a demo's name would show who we're pitching. Once
`trueflux.agency`'s DNS is on Cloudflare, demos switch to one wildcard
certificate, which names none of them:

  1. Create a Cloudflare API token that can only edit `trueflux.agency`'s
     DNS, and put it in `/etc/caddy/cloudflare.env` on the server as
     `CLOUDFLARE_API_TOKEN=...` (root only; the server already loads it).
  2. Add a placeholder `TXT` record at `_acme-challenge.trueflux.agency`, so
     the `*` record doesn't also answer for the challenge name.
  3. In the `*.trueflux.agency` block, replace `on_demand` with
     `dns cloudflare {env.CLOUDFLARE_API_TOKEN}`.

### Caching

`snippets/common/asset-cache` sets `Cache-Control` by the kind of file:

| File | How long browsers keep it |
|---|---|
| Fonts (`.woff2`) | A year |
| CSS, JS and images asked for with `?h=<hash>` | A year |
| CSS, JS and images asked for without it | A day |
| Pages and everything else | Checked with the server before each use |

It's `public` on client domains and `private` on demos, so nothing between
the server and the visitor's browser keeps a copy of a demo. `bin/dev` leaves
it out, so a rebuild shows at once.

### Building the server

`server/setup.sh` builds the static server from a fresh Debian 13 droplet.
Paste it into the droplet's **User data** when creating it, and it runs once
on first boot (logged to `/var/log/cloud-init-output.log`). It installs
Caddy's official package with the Cloudflare DNS plugin, creates the `phil`
(admin, SSH key only, full sudo) and `deploy` (may only reload Caddy) users,
turns off password and root logins, sets up a firewall allowing SSH and
web traffic only, and turns on automatic security updates. Then deploy this
repo's Caddy config and each site as usual.

### Local development

`bin/dev` runs `zola build --base-url http://<host>` and then
`caddy run --watch` with `Caddyfile.dev`, which serves `public/` on
`$CADDY_HOST`:

```
http://{$CADDY_HOST:localhost:3000} {
	import trueflux-static
	root public
}
```

The `http://` prefix matters — Caddy treats `localhost` as an internal
trusted name and gives it automatic HTTPS regardless of port, so without it
`bin/dev`'s build (plain `http://` base URL) and what Caddy actually serves
would disagree.

### Deploying

`bin/deploy-site` rsyncs the built `public/` to the static server, connecting
as `deploy@static.trueflux.agency`. It sends the pages last, so none is up
before the CSS and JavaScript it links to. It takes the domain from `base_url`
in the site's `zola.toml`, which names the `/usr/share/caddy/<domain>`
directory the site is served from, so every site needs its own domain. `bin/deploy`
connects the same way to deploy this repo's Caddy config.

The reusable `deploy-zola-site.yml` workflow pins the Zola version, checks
out the site (with LFS and submodules), builds it and runs its `bin/deploy`.
The server's host key is in `.github/known_hosts`. The workflow always
reads it from this repo's latest `master`, not the site's pinned `caddy`
submodule, so a new server only needs this file updating.
