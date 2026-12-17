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

### Contact forms

Sites with a contact form post it to `https://trueflux.agency/api/contact_form`
(TrueFlux's `Api::ContactFormController`), which emails the enquiry on.

  - The form's hidden `token` comes from the site's contact form in
    TrueFlux's admin (or the agent API), which also sets who enquiries are
    emailed to. After submitting, the visitor is sent to the site's
    `/thank-you` or `/error` page. An unknown token is rejected.
  - The form includes the shared Cloudflare Turnstile widget — in the site's
    template, `{% import "turnstile.html" as turnstile %}` and
    `{{ turnstile::widget() }}`. The widget only renders on domains listed
    in its Cloudflare dashboard config, so a site's domain needs adding
    there.

### Google Analytics

Set the site's GA4 measurement ID in `zola.toml`:

```toml
[extra]
ga_measurement_id = "G-XXXXXXXXXX"
```

and include the shared tag in `base.html`'s `<head>`:

```
{% include "google_analytics.html" %}
```

It's only rendered by `zola build`, so local visits aren't counted.

### Trade sites

Websites for trades (plumbers, electricians and so on) each have their own
design, but share the parts that have to work the same everywhere, in
`templates/trade/`:

| Partial | What it does | Use it |
|---|---|---|
| `head.html` | Title, description, canonical URL, noindex for the 404 page and pages with `noindex = true` under `[extra]`, sharing tags, structured data and Google Analytics | `{% include "trade/head.html" %}` in `<head>` |
| `schema.html` | schema.org structured data for the business (`head.html` includes it) | |
| `call_bar.html` | Call and WhatsApp buttons, tracked | `{% include "trade/call_bar.html" %}`; set `call_bar_class` first to change its class |
| `contact_form.html` | The enquiry form, with Turnstile, tracked | `{% import "trade/contact_form.html" as contact_form %}`, then `{{ contact_form::form(token=config.extra.contact_form_token) }}` |
| `tracking.html` | Counts call and WhatsApp taps and enquiries in Google Analytics, for the monthly report. Tag any other call or WhatsApp link with `data-track=call` or `data-track=whatsapp` | `{% include "trade/tracking.html" %}` before `</body>` |
| `icons/` | Phone and WhatsApp icons | `{% include "trade/icons/phone.html" %}` |
| `sitemap.xml`, `robots.txt` | A sitemap leaving out `noindex` pages, and a `robots.txt` pointing at it | Symlinked in (below) |

The contact form is a macro, not an include, because Tera only lets an
include use macros imported by the page itself.

They read the business's details from `[extra]` in `zola.toml`:

```toml
[extra]
business_name = "Plumbshot"
schema_type = "Plumber"            # schema.org type, e.g. Electrician, RoofingContractor
phone = "+447737932693"            # E.164, for tel: links and structured data
whatsapp = "447737932693"          # optional; no WhatsApp button without it
whatsapp_message = "Hi, I need a plumber for"  # optional
areas = ["Dartford", "Crayford"]   # towns covered, for structured data
services = [{ name = "Leaks and burst pipes" }]  # or [[extra.services]] tables; name is used
contact_form_token = "..."         # from the site's contact form in TrueFlux's admin
og_image = "assets/images/og-image.png"  # optional; the 1200×630 share image (this is the default)
ga_measurement_id = ""             # optional
```

The site also needs `/thank-you` and `/error` pages for the form to send
people to.

To set a trade site up, link in `bin/dev` and `bin/deploy` as in step 1 of
[Adding a new site](#adding-a-new-site), then the whole folder, which
brings the Turnstile and Google Analytics partials with it, and the sitemap
and robots templates from it:

```sh
ln -s ../caddy/templates/trade templates/trade
ln -s trade/sitemap.xml templates/sitemap.xml
ln -s trade/robots.txt templates/robots.txt
```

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
  - **A client's domain:** point its DNS at the server (a `CNAME` to
    `static.trueflux.agency`, or an `A` record to `138.68.143.140` for an apex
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
   ln -s ../caddy/templates/turnstile.html templates/turnstile.html
   ln -s ../caddy/templates/google_analytics.html templates/google_analytics.html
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
       secrets:
         ssh_private_key: ${{ secrets.<SITE>_SSH_PRIVATE_KEY }}
   ```

   and add the `deploy` user's private key as that repo secret.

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
bin/deploy                         # Deploys this repo's Caddy config to the server
bin/dev                            # Sites' local dev script
Caddyfile.dev                      # Local dev config bin/dev serves sites with
bin/deploy-site                    # Sites' deploy script
templates/                         # Shared Zola partials (Turnstile, Google Analytics)
templates/trade/                   # Shared partials for trade sites (SEO, form, call buttons, tracking)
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
as `deploy@static.trueflux.agency`. It takes the domain from `base_url` in the
site's `zola.toml`, which names the `/usr/share/caddy/<domain>` directory the
site is served from, so every site needs its own domain. `bin/deploy`
connects the same way to deploy this repo's Caddy config.

The reusable `deploy-zola-site.yml` workflow pins the Zola version, checks
out the site (with LFS and submodules), builds it and runs its `bin/deploy`.
The server's host key is in `.github/known_hosts`. The workflow always
reads it from this repo's latest `master`, not the site's pinned `caddy`
submodule, so a new server only needs this file updating.
