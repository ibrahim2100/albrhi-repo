# Albrhi — working context

Read this before touching anything. It is the accumulated reasoning behind the project: what
things are, why they are that way, and which mistakes have already been made so they are not
made again.

Owner: **Ibrahim Ismail AL-Rahn** (`@ibrahim2100`). Arabic is the working language; code,
comments and user-facing strings are English + Arabic.

**How this file is kept.** It is the single source of project context — `AGENTS.md` is only a
pointer to it, because two full copies edited by different tools drifted apart and contradicted
each other. Three rules keep it honest:

1. **A correction goes into the paragraph it corrects.** Appending "Correction: …" beside a claim
   that is now false leaves two answers and no way to know which is current. Rewrite the claim and
   say, once, what the earlier belief cost.
2. **The state lines are moved with the code, not after it.** *Known state* (last section) carries
   every version number; a stale line here is believed first, because this is the file read first.
3. **A rule that lives only in prose gets broken by whoever did not read it.** If a rule can be
   checked by a machine, it belongs in `tools/check.py` (see *Source checks*).

**Before writing or reviewing any Logos file (`.x`, `.xm`), read `.claude/skills/ios-logos-tweak/SKILL.md`.**
It is PoomSmart's `ios-logos-tweak` (MIT) with a block of this project's rules on top, and §4.8 below
says which of its rules are enforced here, which are overridden and why. It is the foundation for how
hooking code is written in this repository, not an optional reference.

Contents: **1** what this is · **2** the lines this project draws · **3** repository mechanics
(build, check, CI, publishing) · **4** engineering rules that apply everywhere (**4.8** the Logos house
style) · **5** per-app knowledge · **6** licensing (removed — what stayed behind) · **7** known state
and open work.

---

## 1. What this is

Tweaks for jailbroken and sideloaded iOS, published as an APT source. **Nine tweaks:** six ship
inside one package, three stand apart.

| directory | package | patches | ships as |
|---|---|---|---|
| `tweaks/instagram` | `com.albrhi.tweak` | Instagram — tested on **410, 439, 441** from one build; **456/457 (since 4.9.0, iOS 27, sideloaded): signing in, downloads, unsent keeping and story-seen hiding work; some features are still dead (§5.1)** | in `com.albrhi`; standalone dylib |
| `tweaks/youtube` | `com.albrhi.youtube` | YouTube — tested on **21.47.6** | in `com.albrhi`; standalone dylib |
| `tweaks/twitter` | `com.albrhi.twitter` | X / Twitter — tested on **12.15** | in `com.albrhi`; standalone dylib |
| `tweaks/tiktok` | `com.albrhi.tiktok` | TikTok — tested on **47.8.0** | in `com.albrhi`; standalone dylib |
| `tweaks/ytmusic` | `com.albrhi.ytmusic` | YouTube Music | in `com.albrhi` only |
| `tweaks/panel` | `com.albrhi.panel` | the Settings app — switches, guide, backup | in `com.albrhi` only |
| `suite/` | **`com.albrhi`** | the five app tweaks and the panel | **the package people install** |
| `tweaks/spotify` | `com.albrhi.spotify` | Spotify — **Swift and Orion, the only one** | built by hand; **not published** (no workflow) |
| `tweaks/nextup` | `com.albrhi.nextup` | SpringBoard + five media apps — what plays next | own package, `nextup-v*` releases — **a GPLv3 port** |
| `tweaks/watch` | `com.albrhi.watch` | SpringBoard + Watch app — pairing a newer watchOS | own package, `watch-v*` releases — **an MIT port** |
| *(not in this repository)* | `com.albrhi.whatsapp` | WhatsApp — tested on **26.44.72** | own package, `whatsapp-v*` releases — **source private**, published here as compiled packages only |

- **Albrhi for WhatsApp is the one tweak whose source is not here, and not published anywhere.** Three places, each with one job (the Watusi pattern: a public face, closed source):
  `github.com/ibrahim2100/albrhi-whatsapp-src` is **private** (the code; private licence: free to use, all rights reserved; it reads a few files of `shared/src` from this repository by path);
  `github.com/ibrahim2100/albrhi-whatsapp` is **public and holds no source** (README, art, LICENSE, issue forms, changelog, releases with both `.deb`s — `tools/publish-public.sh` there builds that set from a fixed list and refuses any other file);
  and **this repository's source** carries the packages: `tools/publish.sh` / `publish-pages.sh` in the private repo create the release `whatsapp-v<version>` here (`--latest=false`, so the suite stays "Latest"), put
  `whatsapp/icon.png`, `whatsapp/art/sileo/*.jpg` and `depictions/albrhi-whatsapp.{json,html}` on `gh-pages`, and run `buildsuite.yml` by hand to rebuild the index.
  **Nothing here builds or knows it:** the index gather is per tag namespace, so `whatsapp-v*` is found like `nextup-v*`; it is not in `tweaks/`, so there is no `.no-suite` marker and the suite never merges it; and `make-repo.sh` only
  wipes `debs/`, so the `whatsapp/` and `depictions/` folders on `gh-pages` survive every run. **`dpkg-scanpackages` drops `SileoDepiction` from every stanza** (the field is in the `.deb`s and in no line of `Packages`, so Sileo has only ever been
  shown the HTML page), and `tools/add-sileo-depiction.py` puts it back **for every product in `brand/catalog.json`** (2026-11-16; it was the two WhatsApp packages only while `tiktok` and `twitter` had no JSON). The URL is the one in the `.deb`'s control, or, for the packages built before the field existed, the JSON twin of the
  `Depiction:` page, and **a stanza gets the line only when that file is in the output folder**, so a foreign package in `extra-debs` is still never shown Sileo an error. `tools/make-stub-depictions.py` writes the small depictions TikTok and X never had (their HTML link was 404 since the split); it never replaces a file that exists.
  **Every depiction opens with a header** (`headerImage`, `brand/out/cards-web/<card>.jpg` -> `cards/<card>.jpg`; the card name is a `'card'` entry in `make-depiction.py`'s `TWEAKS`) in the product's own accent. **Sileo fills its header area and crops what does not fit** (which side and how much depends on the phone): the first version reused the wide docs cards (1600x560) and the text ran off the screen. The headers are 1500x720 (the shape WhatsApp's already was) with **everything in one centred group, inside the middle 64% of the width and 46% of the height**, only a glow and a faded icon near the edges (`HEAD` in `brand/build.py`). The wide docs cards are published too as `cards/wide-<slug>.jpg` and are what the landing page's two moving rows show (`tools/repo-index.html`, pure CSS, pause on hover, still under reduced motion). **The two WhatsApp ones are published by the private repository, not here.** **The carousel at the top of the source's page in Sileo is `sileo-featured.json`** (format from developer.getsileo.app/sileo-featured: `FeaturedBannersView`, `itemSize {263, 148}`, banners of `url` = the IMAGE, `title`, `package`, `hideShadow`), written by `tools/make-featured.py` from `brand/out/featured/*.jpg` (1052x592, **no text: Sileo draws the title over the bottom-left itself and advises against text in banners**). Its `package` is the **roothide** id (the owner's phone; one banner names one id, and whether a rootless Sileo finds the other flavour is not known). Not seen on a device. Not seen: Sileo on a device rendering any of it. **The index can be regenerated by hand without a macOS build** (the suite workflow compiles everything even when only a release was added, and its build job once sat in
  GitHub's macOS queue for 20+ minutes): `tools/fetch-published-debs.sh <dir> ibrahim2100/albrhi-repo 3`, a shallow clone of `gh-pages`, `tools/make-repo.sh <dir> <clone> <base-url>`, **then restore the suite's `.deb`s from the clone with `git checkout`** (the live copies went through the workflow's normalise step; the released assets differ by a few bytes), re-run `dpkg-scanpackages` and
  the compression, check that `git diff` of `Packages` is only the stanzas you meant, and push `gh-pages`. That is how WhatsApp 0.3.0 reached the index. **0.5.0 found a hole in the private repo's `tools/publish-index.sh`:** after restoring the served debs it re-ran `dpkg-scanpackages` and re-added `SileoDepiction` for the two WhatsApp ids only, so the new `Packages` lost the `SileoDepiction`/`Section`/`Icon` lines the source's `make-repo.sh` gives every catalogue product (its own diff guard refused, correctly). It now repeats `make-repo.sh`'s post-steps (`add-sileo-depiction.py` for every id in `brand/catalog.json`, `tidy-index.py`, `make-featured.py`); a change to `make-repo.sh` after the scan has to be copied there too. Do not "tidy" those folders away or move the source in. (The repo that was first named `albrhi-whatsapp` was renamed to `-src`
  the day the public one was made; the name now belongs to the public repository.)
  **0.5.1 (2026-11-17) hides WhatsApp's own jailbreak detection** (private repo `Hooks/Bypass.x`, `docs/JAILBREAK.md`): `CLUtility +hasBeenJailBroken` is one `-canOpenURL:` on `cydia://` sent to WhatsApp's own `WAApplication`; SharedModules adds a `dlopen` of MobileSubstrate.dylib, a direct `environ` walk (not `getenv`) for `DYLD_INSERT_LIBRARIES`/`_MSSafeMode`, and a loaded-image scan for substitute/libhooker/Liberty/Shadow/frida. Scoped by the owner to account/login-ban safety only; WhatsApp Pay does not exist on his region, so nothing payments-related exists to carve out. The libc hooks build only for the real jailbreak package, because `SCISubstrateShim.m` implements `MSHookMessageEx` alone. **Not yet seen on a device.**
- Repo `github.com/ibrahim2100/albrhi-repo` · source `https://ibrahim2100.github.io/albrhi-repo/` ·
  browser tools at `…/deb-edit/`. The tested app versions are the newest builds the owner's phone
  accepts, not a ceiling: nothing is pinned, every class is looked up at runtime.
- **The source's look is one family, defined in `brand/`** (`python3 brand/build.py`): one icon template, one stroke and a signature dot, a hue and a glyph per product (generic glyphs, no other company's logo), and `brand/catalog.json`, which says which icon and which Sileo
  section each package id gets. Until 2026-11-16 every package showed one generic orange download arrow in one section "Tweaks", so the source read as one tool repeated. **Applied at index time, not in the packages:** `make-repo.sh` copies `brand/icons/512` to `icons/` and runs
  `tools/tidy-index.py`, so no package is rebuilt and old versions follow; the source's own icon is `tools/logo.png` (the override `make-logo.py` already honoured), and `tools/repo-index.html` is the landing page (one card per product, roothide and rootless as chips, a neutral tile and a
  "third-party" tag for a package that is not ours). A new product needs its glyph in `brand/build.py`, a line in the catalogue and a rebuild of the family. **The fetch of published releases was paginating nothing:** one API page (100) was the whole window, and Watch's newest release sits at
  position 130 of the newest-first listing, so every run but Watch's own wrote an index without Watch (and without NextUp 0.2.1); it is `gh api --paginate` now.
- **`com.albrhi` is the front door for the social apps.** One install, one update, and a new tweak
  arrives inside it. It declares `Conflicts`/`Replaces` on the individual identities (rootless and
  roothide: tweak, youtube, twitter, tiktok, ytmusic, panel) and on `com.dvntm.ytmultimate`, and
  `suite/DEBIAN/preinst` removes them itself (see *Package managers*). **The individual packages are still published and listed** (the index showed them all along, and this file said
  "no longer served" until 2026-11-16: people who installed one would have stopped getting updates if that had been true), but they sit in their own Sileo section, **Single apps**, apart from the front door.
- **`tools/make-suite.sh` merges every `tweaks/*/control` automatically**, skipping any directory
  with a `.no-suite` marker — **Spotify, NextUp and Watch** carry it. Joining the suite is the
  default and costs a version bump in `suite/control`; staying out needs the marker *and* matching
  edits in `buildsuite.yml` (see *CI*).
- **The suite is roothide and rootless**, `com.albrhi` and `com.albrhi.roothide` — separate package
  identities declaring `Conflicts`/`Replaces` on each other. **The owner's phone is roothide.**
- **The repository name is lower case, and that is load-bearing.** Sileo on a rootless device could
  not read the source at all (no `Release` file) while roothide read the same address fine. GitHub
  Pages paths are case sensitive; the request arriving was lower case: `/albrhi-repo/Release` 404 vs
  `/Albrhi-Repo/Release` 200, measured, before the rename. Retyping the source with exact capitals
  changed nothing, which ruled out a typo and pointed at the client lower-casing the path. **A source
  that serves perfectly and a source nobody can read are indistinguishable from this machine.** Do
  not reintroduce capitals into the repository name or any published path.

### Tweaks that are gone — what stayed behind

- **Locket** (a Flutter app) was taken out of the suite on request, then out of the project to
  isolate it completely: `tweaks/locket/` and `buildlocket.yml` are deleted.
- **CarPlay** patched SpringBoard and Camera to put an ordinary app on the car display. It **never ran
  on a device** (0.3.0 and 0.4.0 each looked finished and were not; 0.4.1's fixes for a real iOS 16.1
  report were never observed). It was never in the suite, and the owner's decision is to rebuild it
  from scratch in a repository of its own, because a wrong hook there takes the home screen with it.
- **Deleting a tweak does not stop the source serving it.** The index is built from what is
  *published* (`tools/fetch-published-debs.sh`), so `locket-v*` and `carplay-v*` releases would be
  gathered and offered forever at their last version. Both flavours of both — `com.albrhi.locket`,
  `.locket.roothide`, `.carplay`, `.carplay.roothide` — are named in **`WITHHELD_PACKAGES`**.
  Withholding is an explicit list and never an absence of action. And the suite's
  `Conflicts`/`Replaces` do **not** name them: it has no business deleting a package it never carried.
- **The licence layer** (keys, a free week, short codes, a Cloudflare Worker, an admin app) was removed
  in suite 1.95.0 at the owner's decision: **Albrhi is free.** `shared/src/SCILicense*`, the panel's Licence
  and plans pages, every tweak's licence row, `server/`, `app/`, `licence/` and their tools are deleted from
  the tree (git history has all of it). **The deployed Worker was not touched and is still answering for
  installs older than 1.95.0** — §6 says what that means before anyone switches it off.
- What they taught is kept where it applies below: the bypass-versus-payment line (§2), the `%ctor`
  gate and `SELFCONTAINED` lessons (§4), and CarPlay's display-mechanism notes (§5.9).

---

## 2. The lines this project draws

**Provenance.** Four kinds of source, treated differently, and the difference is the licence:

- **SCInsta (GPLv3, SoCuul)** is the ancestor of the **Instagram tweak, and of nothing else.** Credit is a licence
  obligation, not a courtesy: it stays in-app, in the README, in the package metadata and in source
  headers. Never remove it. **And never widen it:** until 2026-11-17 the suite's `control`, its Sileo page, the panel's About and the README
  all said *Albrhi* was derived from SCInsta, which made months of the owner's own work (X, TikTok, YouTube, the panel, the engines) read as someone else's. The words are
  "began from", on the Instagram tweak only; every other piece of carried-over code is named per tweak in **`NOTICE.md`**, which is where a new port or reference gets its line.
  Copyright of the project is the owner's; what the GPL requires (the licence text, upstream notices in carried files) is kept, and nothing else is claimed for anyone.
- **GPL and MIT code that is carried over**: NextUp 3 by Yves (GPLv3), EeveeSpotify's ad blockers
  (GPLv3), NeoFreeBird by orionblur (GPLv3 — a BHTwitter fork, so the *same* licence as BHTwitter's
  original ideas but a licence that lets code be carried: X's section filter, typing/screenshot
  switches, counts and interface switches), YTMusicUltimate and YTMEnhanced (GPLv3), `watched` by 34306 (MIT, notice shipped inside
  the package), YTKACE's ad gates (MIT) and Mark02's YTPlaybackFix approach (MIT). Every ported file
  is kept diffable against upstream with each edit written where it is, attribution is in `control`,
  the changelog and the panel page's footer, and `tweaks/nextup/CHANGELOG.md` lists every change
  rather than letting the port read as original work.
- **Unlicensed references are read for architecture only, and nothing is copied**: BHTikTok and the
  al3raQe fork, NA9 For TikTok, VibeTok, ProfileBanner (TikTok, by Nasser | NoTimeToChill: four hooks and no licence; its hook table was the list of places to look and nothing was carried over), BHTwitter (the original — NeoFreeBird is a different, GPLv3 case),
  TWIGalaxy, `carsurf`, Regram, InstaPlus,
  Legizmo (a paid tweak — its licence and DRM components were deliberately not examined), and **Rocket for Instagram 4.23.1** (closed source, obfuscated, with a paid store: read for its public feature list and the
  selector names it carries in the clear; store and entitlement code not examined; call recording not proposed — `docs/investigations/rocket-feature-map.md`).
- **VibeTok 1.77 (DeNsor) was read in full on 2026-11-09, as if the source were in hand: all 472 functions of its `__text` decompiled in one Ghidra headless pass and read** (unlicensed, nothing copied; `docs/investigations/vibetok.md`). Its Logos symbols are not stripped; it carries no licence, device-identity or crypto code; its only network calls are a `tikwm.com` GET and a `version.json` fetch. Its settings UI and the class scanner were not read in full. **A Ghidra headless run needs `JAVA_HOME=/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home` (no system Java), and a `DumpAll.java` post-script that iterates `getFunctions(true)` and writes `DecompInterface` output beats asking REA for one function at a time** (472 functions in about two minutes).
- **RyukGram is NOT in that list, and was wrongly in it until 2026-10-15.** Its repository carries a *proprietary* licence (all rights reserved) that forbids reverse engineering and forbids using
  any part of it, README included, to "build, train, or assist a competing product". **The licence is the author's to give; on 2026-11-25 the owner nevertheless instructed, three times, that it be read, and took that decision as his own:**
  first the "Sideload fix" and the receipt/app-group names (strings and class list of `RyukGram.dylib` 1.6.0 for Instagram 456; its public repository holds no source, only localisation files, a Safari extension and notes), then, **for the purpose of restoring this tweak on the newest Instagram**, how it reaches the media for a download (feed, reels, stories), how it keeps unsent messages and how it hides story seen -- by a Ghidra decompile of the dylib (30,441 functions) and its hook table recovered from the `MSHookMessageEx` call sites (`docs/investigations/na9-scripts/`-style: objdump + a script, nothing run). **Nothing was copied; what was taken is the approach, rewritten here**, and each name it uses was re-checked against Instagram 457's own binaries. What it showed for the feed button: the media is not asked of the button's delegate but found as an `IGMedia` in the ivars of the **sibling cell** (the action row's cell has "UFI" in its class name; the media cell is another visible cell in the same section, class name holding Photo/Video/Media/Page, or its `-mediaCellFeedItem`); for reels, the cell's `_mediaAccess` / `_mediaPassthrough` ivar, else `_overlayController`.`_media` (by name, through `class_getInstanceVariable`, then without the underscore, then Swift's `$__lazy_storage_$_<name>`), each accepted only if it is an `IGMedia`. The same approach is in the GPLv3 fork `Qeyf/ryukgramPro` (tested on 434), which may be carried. **Check the LICENSE file before reading a reference, not after:** "no licence file" and "a licence that forbids this" are different things and the second one was filed under the first.
- **ASJTok (TikTok, 2026) and ASJTube (YouTube) have no source in their repository** (a README and pictures; the builds are compiled) and no licence. 0.23.0 took only the public feature list, and every hook in it was found by our own reading of the TikTok
  binaries. **On 2026-10-27 the two compiled dylibs themselves were opened with REA** for their hook tables and what each replacement returns (nothing copied; store and entitlement code not examined) -- `docs/investigations/asjtok-asjtube.md`. TikTok 0.26.0 took nine small
  features and one jailbreak selector from that reading, each re-measured in 47.1.0 (§5.4). What was not taken on purpose: saving every story somebody opens automatically (holds others' temporary content without their knowledge), an auto-like button in LIVE, `PIPOStoreKitHelper`, and
  ASJTube's twelve `…Attestation…` getters forced to 0 (the same shape as X's `app_attest_*`, §2 Money) and its background-play getters (a Premium feature, the owner's call).
- **OSTikTok 1.3.1 (TikTok 47.4.0, 2026-11-01) is a closed, licensed, obfuscated and signed product** (a License page with activation and a subscription, a signed `OSTikTok.integrity`, Secure Enclave and ECDSA imports, random `OS_…` class names) with no licence file in the package. It was read for its public feature list and the TikTok classes and selectors it names, nothing copied, and **its licence, activation, integrity and anti-tamper code was not examined**
  -- `docs/investigations/ostiktok.md`. REA (Ghidra) timed out four times on it, so the hook surface was recovered with `dyld_info`, `objdump`, `tools/ref-leads.py` and a class-to-selector pairing against 47.4.0's own `MusicallyCore`; the full hook table and what each replacement returns are **not** known.
- **YTLite 6.0 / "YouTube Plus" (dvntm, `com.dvntm.ytlite`, 2026-11-03) is a closed 39 MB dylib with no licence file in the package, a public repository that declares none, and an access layer of its own** (licence status, device linking, signature and AES-GCM imports). It was read for its public feature list, its resource strings (the 25 licence/donation ones set aside unread) and the YouTube selectors it names, paired against YouTube 21.41.5; **nothing was copied, its access layer was not examined, the binary was not run, and no hook table was recovered** (`_logos_*` stripped, YouTube class names not in the clear; REA opened it and `inspect_macho` answered, the whole-image analysis timed out at 330 s) -- `docs/investigations/ytlite.md`.
- **OmniGet (`OpenSelena/omniget`, GPL-3.0, desktop Tauri/Rust/Svelte) was read in depth on 2026-11-05 (its Instagram, X, TikTok, YouTube, Reddit, Threads code, the download engine, queue, and its tools folder), not run; nothing copied.** YouTube goes through the external `yt-dlp` (with a SABR client cascade `tv_downgraded, ios, android, web_safari` and a check that detects a degraded 360p-only answer); Instagram through the web `/api/v1` and GraphQL with a doc-id that is re-scraped when it goes stale; X through guest-token GraphQL, then the syndication endpoint (token = base36 of `id/1e15*pi`), then the page; TikTok through the page's `__UNIVERSAL_DATA_FOR_REHYDRATION__` JSON (`playAddr`, `downloadAddr`, `bitrateInfo`). **Nothing of that runs inside an iOS app, and nothing there is newer than what this file already records.** What it has that we do not: an AIMD per-host chunk concurrency with a global connection budget, a 403 header ladder, a sniff of a finished file's first bytes to reject an HTML page saved as media, a batch pre-flight (disk space and login before starting), named root causes with one action each, a re-download diff, and a precomputed silence map the player skips (Overcast's Smart Speed). Its SponsorBlock client is hashed-prefix like ours and offers `exclusive_access`, `poi_highlight` and `chapter`, which we do not. Its Udemy/Hotmart course downloader and its follow/unfollow automation are not something this project does (§2). The ranked idea list is in the memory note `omniget-reference`.
- **A reference tweak's selectors are a map of *its* build, never a manifest of ours.** NA9's list
  was written against an older TikTok (`downloadHDVideo`, `canDownload`, `isPreventDownload` are not
  in 46.4.0); InstaPlus hooks six selectors that do not exist in Instagram 410, even as strings;
  BHTwitter has four switches with no target in X 12.20; TWIGalaxy's binary still names a class
  that is not in X 12.15. Check each selector against the running build before hooking.

**Money.** A tweak that hands somebody a paid subscription is taking money from the app's developers,
not modifying a device, and this project does not do it — however often it is asked. Refused:
Locket's `Check0verPlus.dylib` (fakes RevenueCat entitlements), the Spotify and YouTube Music
"Premium" spoofs (`-isPremiumSubscriber` → YES on six classes), YTKACE's queue "without Premium" and
Premium logo, and TikTok's `PIPOStoreKitHelper -isJailBroken` (it sits inside the in-app-purchase
surface; the same question is answered by six other checks that *are* hooked). **A jailbreak-detection
bypass is different**: Locket and TikTok *report* the jailbreak to analytics and attribution SDKs
where it can count against an account, and answering as an unmodified phone would is hiding, not
taking. The reason is recorded next to the code each time, because "no" without a reason is
re-litigated.
- Spotify audio quality cannot be raised: `high-bitrate`, `very-high-bitrate` and `audio-quality` are
  account attributes the server sends, rewritten only by the Premium spoof. There is no 320 kbps
  hidden on the device. The ad blockers never consult the subscription state — measured in the
  upstream sources before a line was copied — which is why they could be taken and the rest could not.
- **`app_attest_*` is not offered in the X tweak.** Those keys are how X proves to its servers that the
  device is unmodified; switching them off is telling the server something it will not believe, on an
  account that can be locked for it.

**Telling an outside service what somebody is watching** is a cost paid only by whoever chose it, so
every such feature is **off until turned on and says so on its own row**: TikTok's external HD fetch
(`tikwm.com`), SponsorBlock for Spotify podcasts and YouTube Music, YouTube Music's lyrics sources
(on because asked for by name; translation is a separate off-by-default switch needing the user's own
key). YouTube's SponsorBlock uses the *private* hash lookup so the server cannot tell the video. The
line is not "never touch a third party"; it is that a privacy cost is never paid on someone's behalf
without telling them. The same goes for the *hold*: Albrhi Watch makes iOS say "up to date" in a
sentence the tweak caused, so the Software Update page names Albrhi as the reason. **A tweak that makes
the system state a fact about your device, without saying it did, is worse than the thing it hid.**

**Telling the server something untrue about the device is a cost, and the row that causes it says so and is off by default.** TikTok's region choice (§5.4) and the profile-background switch (0.25.0) are the two: the second sends
`profileBgInAllowList = 1` with the profile request. A tweak that only *shows* something on the device the person holds is a different thing from one that changes what the server is told.

**Hiding is not forbidding.** "Hide Spaces" in X set `voice_rooms_consumption_enabled: NO`, which tells
X the account may not *listen* to a Space at all, so a link somebody sent came back "unavailable". The
strip is hidden by withholding `-_t1_initializeFleets` and the tab by its own `audiospace` entry;
neither ever needed the key. The name on a switch is the promise, and «إخفاء» is not «تعطيل».

**Never erase what somebody already has because a switch went on.** X's `clearRecentSearches` exists
and is deliberately not called; keeping unsent messages never restores them *as though nothing happened* —
a tweak that leaves no trace of what it decided is deciding on your behalf without saying so, so the
message is marked.

**Wording.** "Free and open source" was removed from every description while the software needed a licence
to run. **That reason is gone (1.95.0) and the words were not put back** — descriptions say what a tweak does;
whether to say "free" again is the owner's call. **Dropping a word is not dropping an obligation** — GPLv3 is
named where it applies, MIT for Watch, and every credit is exactly as before. The Arabic name is
**البرهي**, never البرهان (a different word; eighteen strings once said it).

---

## 3. Repository mechanics

### 3.1 Layout

One tweak per directory under `tweaks/`: its own `Makefile`, `control`, filter plist, `CHANGELOG.md`
and `src/`. Nothing outside it knows which app it patches.

```
tweaks/<app>/        a complete Theos project (control Version drives the release)
suite/               com.albrhi — control, DEBIAN/preinst, CHANGELOG.md
shared/              tweak.mk, SCIPanelGate, SCIKVC, SCIResponder, Prefs/ — what every tweak shares
docs/                investigations/ — what was measured, in what order, and what turned out wrong · audit-2026-10.md — the whole-repo audit and what it left open
tools/               checks, APT index, depictions, signing, injection, browser tools (§3.6)
modules/ vendor/     third-party code (JGProgressHUD, dav1d, LightMessaging, libSandy, FLEXing)
extra-debs/          drop a .deb here and the source publishes it
build.sh <tweak> <mode> · build-dev.sh (local, skips packaging)
```

Per-tweak specifics worth knowing: Instagram's `src/Settings/Pages/` self-register in `+load` through
`SCISettingsRegistry` (a builder returning no rows is not drawn; adding a feature means adding one file)
and **every Instagram download goes through `SCIMediaDownloader` — do not add a second path** (before it
existed each surface built its own call and settings applied to one of them). YouTube's pipeline is in
`src/Features/Download/` (`Center/` is the library, player and tabs). X's feature switches live in
`src/Features/Switches/`. TikTok's `TikTokHeaders.h` records which confirmation bar each class meets. **TikTok's source carries code and one-line summaries; the reasoning that used to sit in its comments lives per file in `tweaks/tiktok/NOTES.md`** (read it before changing a file there; the owner's rule since 2026-12-02: no narrative in the code). Its folders: `Features/Media` (resolving what a video or photo post offers: links, photos, store, probe), `Features/Download` (saving: video, photo posts, ranking, picture files), `Features/Button` (rail, button, date label, author row).
NextUp is a near-verbatim copy (`NU*` prefix and layout kept so it can be diffed against upstream);
everything the port adds is in `src/NUAlbrhi.m`.

### 3.2 Adding a tweak

Create `tweaks/<name>/` with a `Makefile` ending in `include $(ROOT)/shared/tweak.mk`, a `control`, a
filter plist named after `TWEAK_NAME`, and `src/` with at least `Localization/SCILocalize.m` and a
`SCIVersionString` matching `control`. `tools/check.py` finds it, `./build.sh <name> rootless` builds it,
and `make-suite.sh` merges it. **A tweak earns its own publishing workflow only when it has nothing to do
with what the suite bundles** — copy `buildnextup.yml`'s shape (own version gate, own tag namespace, own
assets, a `.no-suite` marker). Taking one *out* of the suite touches **three places, checked together**:
the `.no-suite` marker, the `!tweaks/<name>/**` line in `buildsuite.yml`'s `paths:`, and the "holds every
tweak" assertion in that workflow. Spotify once left with the first two and the next suite release failed
*after compiling everything*, because the assertion still demanded `AlbrhiSpotify.dylib`.

### 3.3 Versions — four numbers move together

Bump the tweak's `control` **and** its `SCIVersionString`, add a `CHANGELOG.md` entry (release notes and
the Sileo depiction are generated from it), **and bump `suite/control`** — `com.albrhi` is rebuilt from
every tweak and its version is its own. `buildsuite.yml` asks the remote whether `v${SUITE_VERSION}` is
tagged and, finding it, prints "already released — building, not releasing": compiled, thrown away, a green
run, no update offered. The fourth number is the only one a device ever sees. Then update *Known state* (§7).

### 3.4 Building locally

Build locally before pushing — the CI round trip is five minutes, the local one under one. Per machine:

```bash
brew install ldid make dpkg            # dpkg only for dpkg-deb; it cannot install here
git clone --recursive https://github.com/theos/theos.git ~/theos
# + iPhoneOS16.2.sdk from xybp888/iOS-SDKs into ~/theos/sdks/ (the SDK CI uses)
export THEOS=$HOME/theos
export PATH="/opt/homebrew/opt/make/libexec/gnubin:$PATH"     # GNU make; Apple's fails Theos
python3 tools/check.py && bash build.sh <tweak> rootless
```

**roothide needs a second Theos.** A rootless package carries everything under `var/jb`; a roothide one does
not, because roothide decides its prefix on the device — and **Theos settles that when it stages, so the
flavour is chosen by which Theos builds it, never by the control file.** The `roothide` scheme exists only in
the fork (`git clone --recursive https://github.com/roothide/theos.git ~/theos-roothide`; copy `sdks/` across).
`tools/build-local.sh [suite|<tweak>] [roothide|rootless]` builds roothide by default into `~/Desktop/Albrhi/`
and **proves the flavour from the staged paths rather than the filename**, refusing to copy a mismatch out
(1.0.2 shipped a "roothide" package built from a rootless tree and it installed as rootless).
`tools/build-dylibs.sh` builds the four standalone dylibs into `~/Desktop/Albrhi-Dylibs`.

**A local build carries a `+N` suffix** (`1.82.0+1`): dpkg sorts it above `1.82.0` and below `1.82.1`, so every
local build installs over the last one and the published number space is untouched. Holding the version while
the content changes makes a build indistinguishable from the installed one, and the package manager correctly
does nothing — two rounds were once spent on code that was never on the phone. **A `+N` is for this machine and
must never be pushed**: committed to main it becomes the version CI reads and the publish step refuses
`v1.76.0+1` — a red run for a build never meant to leave the Desktop. Strip it by editing the values back, never
with `git checkout -- <file>` (that threw away a day's diagnostic marks once).

**Build every target CI builds, not only the dylibs you changed -- measured 2026-11-10.** A new shared file reached the four standalone dylibs (`tools/build-dylibs.sh`, all green) and broke the Settings panel in CI (`Undefined symbols: _SCISafeLaunchPaused`): `tweaks/panel` links `shared/bundle.mk`, and NextUp and YouTube Music list `SCIPanelGate.m` in their own makefiles, so **a source that `SCIPanelGate.m` starts calling must be added in all four places** (`shared/tweak.mk`, `shared/bundle.mk`, `tweaks/ytmusic/Makefile`, `tweaks/nextup/Makefile`, and `tools/sim-panel/build.sh`). Before pushing anything under `shared/`: `bash build.sh panel rootless && bash build.sh nextup rootless && bash build.sh watch rootless && bash build.sh ytmusic rootless && bash tools/build-local.sh suite rootless`.

**What compiling does not catch**, measured: `cellClass` set to a string where Preferences wants a Class (crashed
Settings), a constraint built from `bounds` at construction time, an `objc_msgSend` cast to the wrong return
type (crashed TikTok), and a hook signature guessed from a name. Compilation is the second of three gates; the
third is a device. That is what the Diagnostics pages are for — and why host tests exist for pure logic (§3.5).

### 3.5 Source checks and host tests

`python3 tools/check.py` runs in CI before Theos, so a typo fails in seconds, not after a five-minute compile.
Run from the root it re-executes once per `tweaks/*` directory (a failing tweak is named, the others still run).
**Twenty-eight rules, each from something that actually broke or from the Logos skill (§4.8)** (plus the repository-wide ones, below):

1. duplicate `@interface` — compared per **translation unit** (transitive quoted-import closure), not per file
2. brace balance and `%hook`/`%group`/`%subclass`…`%end` pairing — one **scanner** that knows comments, strings and
   character literals (stripping them with regexes in sequence created two false findings for every one it fixed)
3. a hooked class that touches `self` (property, message send, or as a ternary operand) but is never declared —
   Logos leaves a forward declaration that can be sent *no* message; Apple-prefixed classes are skipped
4. `%orig` sharing a line with braces or unbraced control flow
5. unterminated string literals (comment-aware, so `https://` is not a hit)
6. localisation parity, undefined keys, a missing table
7. `control` version equals `SCIVersionString`
8. project symbols used without their header, resolved transitively (the class half builds itself from every
   `@interface` in the tweak's headers)
9. quoted imports that resolve to nothing, against the makefiles' `-I` flags
10. a header promising a method its `@implementation` never defines
11. a block variable that calls itself (ARC rejects the retain cycle — a build failure, not a leak)
12. a `%hook` whose class name is never bound anywhere
13. an untyped `NSDictionary`/`NSArray` subscripted for a property; a getter returning `void`
14. `self.<property>` inside a `%group` whose class is named at runtime (`self` is `id`)
15. a C function in a header imported by `.xm`/`.mm` without `extern "C"` — **including headers in `shared/`**
16. a local assigned and never used (`-Werror`); **16b** a column-0 `static const` never used (a different warning)
17. an `SCI…()` call defined in no header this tweak can reach
18. `--` inside a `.plist` XML comment (illegal XML; the project's own prose uses `--` constantly)
19. a `%new` parameter written with an attribute — Logos pastes the written type into `@encode()`
20. a parenthesis left open at the end of a line in `control` (Theos validates line by line, *after* a clean compile)
21. a `layout/DEBIAN` maintainer script not marked executable — **read from the git index**, not the working tree
22. an `SCI…()` function that only exists in a *different* tweak (`SCIPrefEnabled` is YouTube's, written into X)
23. **`-valueForKey:` on somebody else's object** — use `SCISafeValueForKey`/`BoolForKey`/`NumberForKey` from
    `shared/src/SCIKVC.h`
24. a `PSTitleValueCell` that sets a `value` and has no getter (a title-only cell of that kind is an ordinary row)
25. a second copy of the "find the key window" walk in a tweak that already has `SCI<..>KeyWindow(void)` (YouTube wrote it ten times, each a little different, and a fix to one reached none of the others); a deliberate different question says `sci-allow-keywindow` on its line
26. a `SCIPref…` macro that nothing reads — a switch that does nothing is a screen that lies (found by deleting `h264_only`, which had a macro, a default and a row and no reader once the filter was gone)
27. **a bare `%new`** — always `%new(typeencoding)` (the `ios-logos-tweak` skill; a bare one makes Logos build the encoding at run time from `@encode(T)`, which is where rule 19 comes from). `tools/logos-new-encodings.py --apply` fills it in and `--check` proves a written encoding is the one Logos would have computed. NextUp, a verbatim port that must stay diffable, is exempt
28. **`MSFindSymbol(NULL, …)`** — a global symbol search through every loaded image; name the image that owns the symbol (same skill). Nothing here called it when the rule was added

**Repository-wide checks** (`tools/check-repo.py`, run first by `check.py`) are the rules that were paragraphs: no `+N` in anything **staged** (a local build's `+N` sits in the tree and is none of its business; CI checks the tree);
a changelog's newest entry equals the `control` version, for every tweak and the suite; README badges, the README table and *Known state* equal the `control` version; **the suite is bumped whenever a tweak in it
is** (local only: compares with `HEAD`, which CI's shallow clone does not have); `.no-suite` and `buildsuite.yml`'s `!tweaks/<name>/**` agree; every workflow that publishes takes `albrhi-pages`; and a step id named
in an `if:` exists. Each was proved by reintroducing its bug. They found nothing in the tree when first run — the value is the next push, not the last one.
**A check that cries wolf gets ignored.** Rules are fixed in the rule, never in the code being checked, and **the
other tweaks are the oracle**: they build under `-Werror`, so any finding in them is by definition a false
positive. When a rule fires on imported code that builds clean, suspect the rule. Rule 16 once reported
`NSString *page = …` as `age` (a non-greedy pattern ate into the name): 180 false findings. The orphan count
(unused localisation keys) once read 54 in X where 5 were real, because keys handed to something that localises
later never appeared inside `SCILocalized(@"…")`; accepting a bare quoted occurrence fixed it and the first
attempt reported **zero** everywhere (the table file counts as a file) — **a zero is worse than an over-count,
it reads as checked and clean.** If you add a rule, prove it fails by reintroducing the bug.

**Host tests** run pure logic on the build machine against the macOS SDK: `bash tweaks/ytmusic/tests/host/run.sh`
(LRC parser, matching pipeline, caches, romaniser, extractors — 29 tests in about a second) and
`bash tweaks/youtube/tests/host/run.sh` (the transport), `bash tweaks/instagram/tests/host/run.sh` (the deleted-messages log) and `bash tweaks/twitter/tests/host/run.sh` (X's timeline section filter — the code is copied out of the `.x` by marker, so what passes is what ships). A hook needs a device; a parser does not, and several of
this project's most expensive bugs lived in exactly that layer. `bash tools/run-host-tests.sh` runs every `tweaks/*/tests/host/run.sh` (found by glob) and the class-dump diff tool's self-test. Added since: the direct route's format choice and quality ladder (`SCIYTDirect`,
the pure part was moved into `+ladderForVideos:audio:videoID:` so it could be copied out by `// host-test:begin` marker), the panel's "newest version in `Packages`", TikTok's kind rank and demoted origins, and TikTok's animated-WebP-to-GIF conversion and the cut that removes a commenter's name from a copy (both copied out of the sources by marker).
**Not covered, stated:** TikTok's comparator that orders measured links (it sits inside a method that makes network requests), `SCIYTFragments` (needs a fragmented MP4 fixture), and everything about what the apps
actually serve, which only a device says. **The YouTube Music harness had been failing** (no include path for `shared/`, `SCIKVC.m` not compiled, and newer UIKit refusing an app with no scene) while this file
said "29 tests in about a second" — a test nobody runs in CI is a test that rots; the three are fixed and it passes again.

### 3.6 Tools

| tool | what it is for |
|---|---|
| `check.py` · `check-repo.py` | the rules above · the repository-wide ones |
| `objc-classes.py` | a class's real method list, **declared property types**, ivars, class methods and **type encodings** out of a Mach-O's ObjC metadata; `--find-method` / `--find-ivar` answer "who answers this selector / owns this field" |
| `audit-features.py` | **which features still attach to a new app build, in one command** (`<app.ipa> --tweak tweaks/x`): unpacks it, reads the executable and the big frameworks, matches renamed Swift classes, counts a method as the system's only if UIKit really answers it, reports by feature file and lists switches with nothing left behind them. "Attaches" is not "works" |
| `objc-diff.py` | **what changed between two builds, among the classes a tweak names** (`<old> <new> --tweak tweaks/x`), and `--check <build> --tweak tweaks/x` for one build: every `%hook` on a class the build lacks or on a selector nothing in the class chain declares (rule 4.2, automated; chain read through chained-fixup **binds**, so `UIView` is a name and not `?`; generated protobuf getters are reported as unknowable, not as missing). Fed by `objc-classes.py <binary> --dump` (YouTube 21.34.3: 33,263 classes in 17 s). 9 self-tests on two compiled dylibs |
| `logos-new-encodings.py` | `%new(typeencoding)`: **`--apply`** writes the encoding into every bare `%new` from what Logos itself generates, **`--check <dir>`** runs Logos on the file as written and again with every `%new(…)` reduced to a bare `%new` and compares method by method (group, class, selector). Found its own `--apply` wrong once: Logos emits the default group before named ones, so filling in by source order swapped two encodings in `SCSettingsMenuEntry.x` — the check said so, which is why `--apply` is never trusted without it |
| `ref-leads.py` | **the app-side selectors a reference tweak names** (Apple's SDK vocabulary and the reference's own selectors subtracted; `--tweak` splits off what our sources already name; licence/store selectors listed apart as *not examined*). Rocket: 1,376 raw → 106 leads, 13 already ours. A lead is unverified until the app's own binary is asked |
| `doctor.sh` | readiness: Theos, SDK, GNU make, ldid, dpkg, roothide Theos, Xcode, node, `gh`, the hook, and (optional) Java and Ghidra — each with the fix. Read-only. The shape is REA's `rea doctor` |
| `make-suite.sh` · `merge-control.py` | merge the staged trees into `com.albrhi`; refuse a tree that does not match the scheme; **keep the fields Theos computed and override only your own** (replacing `DEBIAN/control` wholesale once threw away what Theos had written) |
| `make-repo.sh` · `fetch-published-debs.sh` | build the APT index **from the published releases**; `WITHHELD_PACKAGES`; guard against two packages sharing name+version+architecture; label rootful/rootless/roothide |
| `make-depiction.py` · `release-notes.py` | Sileo depiction + HTML fallback and GitHub release bodies, **generated from the changelog** so they cannot go stale |
| `build-local.sh` · `build-dylibs.sh` · `build-dav1d.sh` | local suite, standalone dylibs (their check **fails the build if a `SCILicense` symbol is inside** — the removal stays proved), the AV1 decoder |
| `inject-dylib.py` · `ipa-inject.html` | put a dylib into an IPA; entitlements are read with `ldid -e` **before** anything is modified and handed back with `ldid -S<file>` (re-signing with `-S` alone erases them — TikTok carries twenty) |
| `sim-install.sh` · `sim/SimShim.m` | **a decrypted device IPA, with a standalone dylib injected, running in the iOS Simulator** (`bash tools/sim-install.sh <ipa> [<dylib>] [<simulator>]`, about 40 s): every Mach-O is re-stamped from the device platform to the simulator's with `vtool` (an Apple-silicon simulator runs arm64 natively; only the platform stamp stops it), duplicate `LC_RPATH`s are removed (the simulator's dyld refuses them), the bundle is signed ad hoc, and a simulator-only helper swallows the failures a device build does not have (see below) |
| `safari-ext/` | **"Open in app" Safari extensions for sideloaded Instagram, YouTube and TikTok** (2026-11-25; the idea read from Rocket's extension, code written here, `docs/investigations/rocket-safari-extension.md`): a re-signed app gets no universal links, so Safari opens the website; the extension (a script, `map.js` per app + shared `runner.js`, and a 68 KB stub executable) sends the address to the app's own scheme (`instagram://`, `youtube://`, `snssdk1233://aweme/detail/<id>`), where the tweak is. `bash tools/safari-ext/build.sh`, then `python3 tools/safari-ext/add-to-ipa.py <in.ipa> [out.ipa]` (finds the app by bundle id; `--remove` takes it out). **IPA only** — a jailbreak package cannot add an extension to a store app, and needs none. 43 node checks in `tests/` (in `run-host-tests.sh`). **Not seen on a device**: whether the sideloader keeps and re-signs the extension, whether Safari asks per site, and the YouTube path forms and TikTok profile data block are unmeasured |
| `run-host-tests.sh` | every host test, by glob (§3.5) |
| `sim-panel/` | **Albrhi's real Settings panel (`tweaks/panel`) in a throwaway simulator app**: the panel built as a Preferences bundle laid out like a jailbreak (real filter plists beside empty dylibs, a fake `dpkg/status` naming the suite version), loaded by `main.m` after the runtime's own `Preferences.framework`; `LSApplicationWorkspace` is answered with stand-in apps (no icons) because only TikTok is installed. `bash tools/sim-panel/build.sh [-AppleLanguages '(ar)']`. **Measured limits:** the iOS 16.1 runtime is unavailable on this macOS, so it draws with the iOS 27 UIKit (not the owner's 16.1), and an Arabic launch translates the strings but does not mirror the layout (the app is not localised for `ar`; Settings on an Arabic phone is). Newer UIKit also needs a scene (`UIApplicationSceneManifest`) or it traps at launch |
| `sim-player/` | the Download Centre player (the real sources) in a throwaway simulator app, with flags for the resign/become-active case, the arbiter against stand-in YouTube classes, **what the system believes is now playing** (`-nptest`) and the download choice sheet; `bash tools/sim-player/build.sh` |
| `deb-edit.py` · `deb-edit.html` | edit `.deb` metadata (`label` appends `(rootless)`/`(roothide)`/`(rootful)`; `normalize` converts an xz control archive to gzip — the browser tool carries a hand-written DEFLATE because `DecompressionStream` is iOS 16.4+) |
| `make-logo.py` · `repo-index.html` | repo icon in pure Python, the source's landing page (built from the live index) |

**REA (`morluto/rea`, npm `rea-agents` 6.4.0 — 6.8.0 was the newest published on 2026-10-26, not installed — MIT) is installed on the owner's Mac as an aid, not a dependency** (nothing in the build or CI uses it): `npm install --global --ignore-scripts`, registered in
Claude Code as an MCP server by `rea setup --client claude_code` (backup `~/.claude.json.rea.backup`; tools appear after a restart), Ghidra 12.1.4 and JDK 21 from Homebrew. **Measured, not assumed:**
its ObjC metadata matches `objc-classes.py` on classes (adds protocols, categories, implementation addresses; **no type encodings**) and **refuses a binary whose metadata exceeds 64 MiB (YouTube 21.34.3)**;
its decompiler works through Ghidra and names ObjC methods `Class::selector:` (with the colon; `rea search --kind procedures` lists them) — **the one capability we lacked, not yet used on a real app**: the
one attempt, YouTube's 225 MB binary, was cancelled after 11 minutes (the whole binary is analysed before the first answer; a persistent MCP session is the right way to ask several questions of it).
Do not claim it answered something until it has. `rea setup` writes configuration files: ask first.

**Craft Anything (`storytold/craft-anything`, MIT OR Apache-2.0, checked before reading; v0.3.0, early alpha) was downloaded (signed CLI zip, SHA-256 matched the release, Developer ID `DJ6XS33FX8`) and measured on 2026-11-05 as a second engine beside REA; not registered anywhere (`craft-anything-cli setup` writes agent configs: ask first), it lives in the session scratchpad only.** A pure-Rust engine with 301 tools as CLI commands and an MCP server; own decoders, disassembler and pseudo-C. **Measured on real binaries:** `apple-objc-classes-list` on YouTube 21.41.5 (228 MB) gives **exactly our 33,809 classes, none different, and the same method count (152) for `YTSingleVideoController`, in 2 s against `objc-classes.py --dump`'s 17 s** -- but only counts: no selectors, no type encodings, no IMPs, no superclass from the CLI. `native-functions-list` names ObjC methods (`-[GIPTicker nowNanos]`, `name_source: objc`) but **function discovery stops at 50,000 functions in address order** (YouTube has far more: `YTSingleVideoController play` was "not found"), so it covers a prefix of a big iOS app. `native-function-pseudocode` is register-level (`x0 = sub_107c1d79c();`), `objc_msgSend` targets are not resolved, marked `inferred`: **Ghidra through REA is better for reading a function.** **`app-builds-line-up` on TikTok's `MusicallyCore` 47.1.0 vs 47.4.0 (877 MB each) ran in 29 s / 2.7 GB** and paired 2,910 functions (2,067 by masked bytes, 481 by exact name, 362 identical bytes; 40 changed, 761 ambiguous groups), with `differences: ["calls"]` per changed pair -- useful for "did the function we hook change", but partial (50,000-function cap on each side, `discovery_capped` says so) and needs `--max-file-bytes 2147483648` above 512 MiB. **On four tweak dylibs from `~/Downloads` (2026-11-05: our own `com.albrhi.tweak` 3.0.28 and 3.1.4, BHTwitter 4.5 and 5.3) its class lists and per-class method counts were identical to `objc-classes.py` (44/44/56/72 classes, 0 disagreements).** Line-up of our 3.0.28 vs 3.1.4 (1 s, 2,326 vs 2,210 functions, **under the cap and `complete`**) listed the hooks 3.1.4 removed (`IGDSLauncherConfig isLiquidGlass…`, the long-press tuning on `IGImageWithAccessoryButton`/`IGFeedPhotoView`, `IGUnifiedVideoCollectionView setScrollEnabled:`, `recordQualityBreakdownRaw…`) -- exactly what this file says 3.1.4 removed; 234 changed pairs. On BHTwitter 4.5 vs 5.3 (13 s, **capped**) it found 47 removed and 238 added ObjC methods, **every one also in our class diff, which finds 75 and 459**: the cap hides about half of a big dylib's changes, so a line-up is a subset of the truth, never the whole. REA (Ghidra 12.1.4) found 3,013 procedures in the same 1.1 MB dylib where Craft Anything found 2,210, and `get_objc_classes` takes a literal, not a regex. Use it as a fast first look, not as the authority; the authority is still `tools/objc-diff.py --check` and REA. Its rebuild workflow (an AI recreates a site/app/game) is not something this project uses. Its own rule ("never name other reverse-engineering products") is why it never mentions REA; ours is that a reference is read for architecture, with its licence checked first (§2).

**The simulator route (2026-10-29), measured on TikTok 47.1.0:** the app starts, runs its launch, draws the For You feed with this tweak's download button on the rail, and the tweak's own welcome screen appears -- so hooks, banners, menus and settings pages can be driven and
screenshotted from this machine instead of waiting for a phone. Three things a device build needs fixed, each found by running it: the duplicate `LC_RPATH` in `ffmpeg_dashdec`; the app's **Metal libraries are built for the device** ("library was not compiled for the simulator"), whose failed completion handler
TikTok then feeds a nil `NSString` (`strlen(NULL)`); and a texture made from a non-private buffer, which the simulator's driver asserts on. `SimShim.m` handles the last two and logs each as `[SimShim]`. **What it cannot say:** whether it works on the phone -- no hardware video decoders, no App Attest,
a different GPU driver, no camera. A failure here is a lead; a success here is not "confirmed on a device" (§7). **Accepting TikTok's terms and answering the permission dialogs inside the simulator was authorised by the owner on 2026-10-29** (it is a test copy; the notifications, tracking and personal-question dialogs get the least-sharing answer); signing in is never done on his behalf.
**How to drive it, learned in one session:** a tap from the control tool is too short for a `UISwitch` (it toggles the row, not the switch: use `duration` 0.15); a screenshot lags a transition by about a second (wait with `sleep`, or a tap lands on the screen that was leaving); prefs can be written with `xcrun simctl spawn <sim> defaults write com.zhiliaoapp.musically <key> -bool YES` (the app reads them at its next launch); `SIM_KEEP_DATA=1` keeps the app's data across a rebuilt dylib (a plain run reinstalls and erases terms, onboarding and prefs); the pasteboard is `xcrun simctl pbpaste`, which is how a copy row is *measured* instead of looked at. **The simulator's software H.264 decoder (`H264SW.videocodec`) crashes the app at random (a stack-guard `EXC_BAD_ACCESS`, seen four times in one hour, once on every launch for several minutes) and videos render black: that is the simulator, not the tweak**, and photo posts and profiles are the stable surfaces to test on.

Packages are published as `package_version_architecture.deb`, not under the uploaded filename — a converted
package keeps its original name and two flavours once collided on one path. Converting rootless into roothide
mechanically was rejected: whether a binary hard-codes jailbreak paths cannot be known from outside, so the
result installs cleanly and fails on the device. Build both flavours from source.

### 3.7 CI and publishing

| workflow | builds | publishes? |
|---|---|---|
| `buildsuite.yml` | **`com.albrhi`** (+ the four standalone dylibs, individual debs, release assets) | **yes** — `v${SUITE_VERSION}` |
| `buildnextup.yml` | NextUp | yes — `nextup-v*` |
| `buildwatch.yml` | Watch | yes — `watch-v*` |
| `buildtweak.yml` · `buildyoutube.yml` · `buildtwitter.yml` · `buildtiktok.yml` · `buildpanel.yml` | one tweak each | **manual build only, write nothing** |
| `build-dav1d.yml` | the AV1 decoder Instagram links | on demand |

`buildsuite.yml` also carries a **`host-tests` job** (`tools/run-host-tests.sh` on a macOS runner, about 80 s) and **`build` waits for it** (`needs: host-tests`, since the 2026-10-26 audit): it was report-only while these harnesses had never run on a CI image, and it then passed fourteen runs in a row, so a red result now withholds the release; the daily schedule retries, so a flaky runner costs a day and not a release. **First run on CI (suite 1.93.4): all six Mac suites passed (instagram, panel, tiktok, twitter, youtube 11, ytmusic 29),** (a licence-server Node test also ran there and needed a glob rather than a directory; the server is gone and so is that test). **CI time is compiling** (measured on one run: about 7 of 8 minutes; Theos setup 12 s), so caching Theos was not worth adding.

**The suite can be published from the owner's Mac instead (2026-12-10, his request: GitHub's macOS queue refused the job three days running):** `bash tools/publish-local.sh` (`--dry-run` first when the script or the workflow changed). It repeats `buildsuite.yml` from a fresh worktree of HEAD, builds and checks the index before anything leaves the machine, refuses an index that drops a package, then pushes main, releases and writes `gh-pages` (about seven minutes). It cancels a queued suite run and stops if one is already building. **The two are one recipe in two files: a change to the workflow's build or publish steps goes into the script too.**

There is no Spotify workflow. **Three workflows publish and all take the `albrhi-pages` concurrency group** — the
one thing stopping two runs writing `gh-pages` at once.

- **A shared concurrency group cancels a *pending* run**, which `cancel-in-progress: false` does not prevent (it
  protects a run already executing; GitHub keeps only the newest queued member). A commit touching a path two
  publishers watch — `tools/**`, `shared/**` — starts both and silently drops whichever queued second: status
  `cancelled`, not `failure`, no index update. It happened to suite 1.58.15 and again to 1.79.0 (a release
  bundled with an edit to `tools/`). **Before pushing a release, check the same commit does not touch `tools/` or
  `shared/`**; push those first and separately. `tweaks/nextup/**`, `tweaks/watch/**` and `tweaks/spotify/**` are
  excluded from the suite's triggers so a change confined there starts exactly one run.
- **Recovery is built in:** `buildsuite.yml` also runs on a daily cron (05:17 UTC). The version gate refuses a
  version already tagged, so an ordinary day costs one short run and the day a run was dropped it publishes what
  was lost.
- **The index is built from what is published**, so a quiet workflow keeps being gathered at its last version
  (hence `WITHHELD_PACKAGES`). The gather is **per tag namespace** (`v*`, `nextup-v*`, `watch-v*`, …): one
  global window of 40 releases let the suite's constant publishing push `locket-v0.4.1` to position 66 and the
  source silently stopped serving it. A bounded scan shared between producers is a starvation bug waiting for
  one of them to speed up.
- **The gather states what the index must contain and checks it** (`suite/control`, and the running workflow's own
  tweak) — a release published *between* two gathers once made the last deploy a version behind with nothing
  failing. And each run copies its own freshly built `.deb` into the set, because the releases API is eventually
  consistent and a run once finished with an index that stopped at the previous version.
- **A `#` inside a quoted shell string is a word, not a comment.** A note explaining `WITHHELD_PACKAGES` was
  written *between the quotes of the assignment*, so every word of the prose became a withheld package — including
  `com.albrhi`. The build was green, the release published, and the source silently lacked the package most people
  install. Only the step that asks the **live URL** caught it, which is exactly why that step must never be relaxed
  to test the build's own output.
- **A step copied between workflows brings its `if:` with it**, and a condition naming a step id that does not
  exist is silently false (the two store-copy steps carried `steps.release_check…` into a workflow whose gate is
  `steps.gate…` and were skipped). Grep a workflow's own ids after pasting into it.
- **Anything generated must be written to `gh-pages`**, not just handed to a Pages artifact (a depiction generated
  only into one workflow's artifact 404'd a minute after publishing, when the other workflow deployed from the
  branch). `debs/` on `gh-pages` is rebuilt from scratch each run, on purpose, so removals take effect.
- **Pages:** a repository serves from a branch or from a workflow artifact, and which one is a setting no file can
  read; `deploy-pages` works only in the second and polls `deployment_queued` forever in the first, so it was
  removed. `GITHUB_TOKEN` may deploy to Pages and may not reconfigure it. **What decides success is the live URL**,
  checked with `always()`, polling `/pages/builds/latest` until `built` — **a sleep is a guess about how long
  something takes**; every time one was replaced with a question the answer came back immediately and was right.
- **A release that fails while "finalizing" is worse than one that fails outright.** `action-gh-release` creates a
  draft, uploads, then publishes; v1.36.0's publish step 503'd during a GitHub outage, leaving a draft that the index
  cannot see (`.draft == false`) and a gate that says "already released". Publish the draft by hand, then re-run.
  The `deploy` failures in that outage were GitHub's own `pages-build-deployment`, not these workflows.
- **What a suite run does:** read `Version` from `suite/control`; build only if `v${SUITE_VERSION}` is not yet tagged (manual runs accept `force_rebuild`; otherwise reuse the published
  assets); release with rootless and roothide `.deb`s, the four individual `.deb`s and standalone dylibs; rebuild the index **keeping the newest three versions of every package** (so a bad
  build can be rolled back from Sileo; `repo-index.html` shows each package once, at its newest); rewrite the URLs in `control` from the repository the build runs in (so a rename needs no edit);
  write `gh-pages`; then ask the live URL whether it serves the version just built.
- **Per-tweak builds** (the manual ones) need `dpkg` installed on every run, not only build runs (the index needs
  `dpkg-scanpackages` even when compiling is skipped); `ldid` and `make` stay gated.
- **Package managers honour `Conflicts`/`Replaces`; dpkg does not.** `dpkg -i` on a downloaded file unpacks it and
  leaves the old package, so both dylibs end up injected. `suite/DEBIAN/preinst` removes the old ones itself —
  declaring a relationship and hoping is not performing it.
- **Re-signing, linking, flavour:** `otool -L` prints the file's own install name before its dependencies and every
  tweak installs under `/Library/MobileSubstrate/`, so a "no Substrate" check must skip **two** lines (`tail -n +3`)
  or a clean build reads as linked; a standalone dylib must be proved standalone (no Substrate dependency, no
  undefined `MS*` symbol, and **no `SCILicense` symbol** — inverted from "compiled in" when the layer was removed) — `build-dylibs.sh` runs the same three checks
  CI does.
- **Store-copy builds:** `-D` with a quoted string survives make and the shell only as `'"$(VAR)"'`; and `strings`
  answers "no" about a three-character string (default minimum four) — search the bytes for `na9\0` instead.

---

## 4. Engineering rules that apply everywhere

Every line here comes from something that actually broke. They are grouped by the question they answer.

### 4.1 What exists, and what is true of *this* build

- **A class dump is of one app version, and an undated dump is a trap.** The follow-badge crash fix was
  built from a dump that turned out to be Instagram **439** while the reporting device runs **410**; narrowing
  a lookup to an accessor confirmed on 439 alone, in a tweak that serves 410, 439 and 441 from one build,
  costs a feature silently. Date a dump before trusting it — `-autoScrollState` is 410-only,
  `IGSundialAutoScroll` is 439-only.
- **A framework-wide selector dump says a name exists; it never says on what class.** `downloadAddr` is a
  real string in TikTok's framework and on no class here; `bestURLtoDownload` is real in NA9's older build and
  absent from ours; `bitRate` belongs to `TTKECVideoBitModel` while the feed's `AWEVideoBSModel` calls it
  `bitrate`. Every bitrate entry answered `respondsToSelector:` NO, scored zero, and the whole HD comparison
  fell through to SD silently. When the question is "does *this* class answer *this* selector", ask
  `tools/objc-classes.py` — or the device, with `class_copyMethodList` in a diagnostics page, which is that tool
  run where it matters.
- **In a modern arm64 image the quadwords in `__DATA`/`__DATA_CONST` are not pointers**: chained fixups put the
  target in the low 36 bits and metadata above. Unmasked, the class list parses as one entry and every lookup
  says "not in this binary" — a confidently wrong answer. `otool -s` prints little-endian words, so piping its
  hex through a naive decoder scrambles text into clean-looking absence. And **one non-ASCII character moves a
  string literal out of `__cstring`** into UTF-16 `__ustring`, where `strings` and `grep` answer "missing"
  confidently; verify a string by dumping both sections, or verify with a symbol
  (`_logos_orig$Group$Class$selector` is ASCII).
- **The `_objc_msgSend$<selector>` stub symbol is evidence of a selector actually being sent**; its absence is
  evidence too (that is how TikTok's `-playAddr` was demoted and invented names were caught). Grep a reference
  binary for the stub, and for its **Logos symbols** (`Class$selector`), before ranking candidates — reading a
  working tweak's strings is not reading its technique (NA9's symbols answered the architecture question in one
  command after three releases of comparing names).
- **A class present in the binary is not a class the app draws.** `YTSlimVideoDetailsActionView` has metadata in
  21.34.3 and built zero instances over a whole session on 21.32.4; X's `ImmersiveInlinePlaybackButtonsStackView`
  is not in 12.15 at all (its sibling `ImmersiveCardView` is, so Swift classes are covered and the absence is
  real). **Count constructions, not outcomes.** And a class that exists plus a method never called is two
  faults — the app never builds one, or builds it and fills it through a selector this build names differently.
- **An app's classes are not in its executable.** TikTok's live in `MusicallyCore.framework` (785 MB, 1,032,816
  selectors; the executable is a 91 KB stub); X's in `T1Twitter.framework` and the `…SPMMigration` images
  (10,827 classes across 58 Mach-O images; `THFHomeTimelineItemsViewController` is in the *main* executable);
  YouTube's `YT*` classes are ASDK-built. `NSClassFromString` asks every loaded image — bind by it, do not scan.
- **A `%ctor` can run before the app's own Objective-C metadata is registered**, so `NSClassFromString` answers
  nil for a class the app certainly has and the report says "not in this build". Ask again on
  `UIApplicationDidFinishLaunchingNotification` and once more after a short delay, **and count the attempts** — "worked
  on the second try" and "worked immediately" are different facts about a build.
- **A view is not configured when its initialiser returns**: `-hasOfflineButton` at construction would answer NO
  for a button that becomes the download button a moment later. Ask at `-didMoveToWindow`, once per instance.
- **A generated model's getters do not exist until somebody asks.** `YTIPlayerResponse` is protobuf, so
  `class_getInstanceMethod` answers NULL for a getter it has; sending `+instancesRespondToSelector:` first runs the
  resolver. Instagram's `IGDirectCacheThreadUpdate` declares no ivars, no properties and one method
  (`+internal_classInfo` is the tell, one of ~2,800 such classes): ask the named field (`threadUpdates`,
  `mutationIds`, `sequenceIds`) through `SCISafeValueForKey` rather than enumerating — an empty `{}` in a report is a
  question, not an answer. A walk with a depth limit stops one hop short the day the chain grows (2 became 4).
- **A chain confirmed hop by hop is the only kind that has ever worked here**, and the tool prints declared property
  *types* for that reason (`YTIPivotBarItemRenderer.navigationEndpoint : YTICommand` → `browseEndpoint :
  YTIBrowseEndpoint` → `browseId`; TikTok's `photoAlbum : AWEPhotoAlbumModel` → `photos` → `AWEPhotoAlbumPhoto`).
  Fixing the *wrapper* and still asking it for `images` read the post as empty for a release.
- **Matching a row by the English words printed on it only works in English**, and this repository ships to an
  Arabic phone. Thirteen inherited comparisons against `@"Ask Meta AI"`, `@"Suggested for you"` go through
  `SCIMatchesEnglishTitle`, which counts `12 seen, 0 matched`; the Watch hold finds its rows **by structure** (the
  rows after the group whose identifier is `INSTALL_BUTTON_GROUP`). Where there is no confirmed identifier, say so
  rather than guessing one or deleting the feature.
- **A Info.plist is a fact about what a tweak can do, and it is readable from this machine.** YouTube declares
  `NSPhotoLibraryUsageDescription` and **not** `NSPhotoLibraryAddUsageDescription`, so an add-only request falls back
  to the reading key and the prompt is about uploading. The guard accepts either key (that is what lets saving work)
  and `denied`, `restricted` and `notDetermined` need three different sentences.

### 4.2 Hooking safely

- **`-valueForKey:` is not a safe probe — it runs the app's code.** It calls the real getter when one exists and
  reads the ivar when not; raising is its last resort. The follow badge probed twelve guessed keys on every object up
  the responder chain from `-layoutSubviews`, behind a comment asserting a missing key "just throws (caught)", and
  changing a profile picture crashed the app. **`@catch` does not make a probe safe** — it catches `NSException`;
  a Swift getter that traps, a failed assertion or a half-initialised object end the process. Rule 23 enforces
  `shared/src/SCIKVC.h`. KVC resolves a key four ways (`-key`, `-isKey`, `-getKey`, then the `_key`/`key` ivar), so a
  replacement checking one selector silently stops finding values; `SCISafeValueForKey` tries all four, reads each
  getter through a cast taken **from its own type encoding**, and reads the ivar with `object_getIvar` only when the
  runtime says it holds an object (which executes nothing — why it is *safer* than KVC, not merely equivalent). A
  scalar getter is a real answer of the wrong kind: `SCISafeValueForKey` returns nil for it and `SCISafeNumberForKey`
  asks for the number (grep converted sites for `boolValue`, `integerValue`, `isEqual:@(` before a sweep).
  **`class_getInstanceMethod` returning NULL does not mean the object cannot answer** — `LSApplicationProxy` and every
  protobuf class resolve selectors dynamically, and `-methodSignatureForSelector:` is what the forwarding machinery
  itself consults. A runtime query that comes back empty is not a fact about the object; test a replacement for a
  Foundation behaviour against the behaviour it replaces.
- **A `%hook` on a method the class does not declare does not politely do nothing — Logos *adds* it**, and an added
  getter with no original replaces whatever the app resolves for itself. Install hooks at runtime, behind
  `class_getInstanceMethod` **and the type encoding you expect** (stand down on a mismatch — non-NULL proves the
  selector exists, not its types). TikTok died repeatedly on a probe declared `(double)`, `(NSInteger)`, returning
  `id`; the real encoding was `v48@0:8@16d24^q32@40`, a `^q` out-parameter. Orion has no equivalent of Logos never
  attaching to a missing class: activating an Orion group whose target is absent is not polite either. Every runtime
  gate records installed / class absent / method absent / the encoding found instead, and counts hits.
- **Ask how often a hook runs, not only whether the method is there.** TikTok's `-viewDidLayoutSubviews` on
  `AWEAwemeBaseViewController` (whose methods are `loadView`, `setModel:`, `viewDidLoad`) ran a quality-ladder walk on
  every layout pass: two unchecked assumptions, one crash. `-setModel:` fires once per video and is the bind point.
  And **`_ASDisplayView` is not a class, it is every view in the app**: a `-didMoveToWindow` hook written to catch one
  ad card fires thousands of times before the first frame, and `accessibilityIdentifier` on a node-backed view can make
  the node materialise. It stands aside until the app is active.
- **Hook the decision, not the fifty-one views that read it.** X's `-boolForKey:` on `TFSFeatureSwitches`,
  `TFSCachingFeatureSwitchProvider` and `TPSTwitterFeatureSwitches` (`B24@0:8@16`) plus `-unsafePeekBoolForKey:`; its
  open-in-Safari was a feature switch (`ios_in_app_article_webview_enabled`, asked 72 times) while three releases hooked
  browser classes and the report's **`0 left to X` said the hook was on a path nothing takes** — the moment to stop
  refining it. **Hook a family's base and allow-list the members** (twenty-six classes descend from
  `T1BaseWebViewController`; sign-in, billing and password-reset browsers are among them, so exact-class compare and
  inclusion, never a deny list). **Count the entry points**: YouTube's collection fills through three selectors
  (`addSectionsFromArray:`, `insertSections:byPosition:error:`, `insertSections:byRelativePositionInSectionList:error:`);
  hooking one made a launch ad vanish after a pull-to-refresh — the refresh came through the filtered door.
- **A hook on a getter is not a hook on the field.** `-bypassOnesie` forced to YES changed nothing (code reading the
  ivar never passes through the getter); writing it through `-setBypassOnesie:` did change the stored value and stopped
  the HLS manifest arriving. Instagram's `IGStorySeenStateUploader` declares three methods and reads `_networker` from the
  ivar, so "`-networker`: installed" beside "receipts blocked: 0" was truthful and meant nothing; 4.2.0 clears the
  field itself, found by **identity** (the ivar holding the object `init` was handed), not by name. TikTok's
  `AWEAwemeACLItem.watermarkType` is forced to zero **at its setter**, for the same reason. **"Installed" beside "0
  blocked" is a finding, not a contradiction.**
- **Prefer the object a hook is already handed over any search for the object.** Instagram's
  `-fullscreenSectionController:willDisplayStoryModel:` hands over the story model and fires on 410 and 439 while a
  list of story class names matched nothing on 439; TikTok's `-configWithModel:`. A candidate is validated against the
  three questions the downloader asks (the model may be the whole reel, not the item on screen), and the accessor is a
  ladder behind `respondsToSelector:` with **which one answered recorded**. A search is a fallback for when the name is
  unknown, never a replacement for a known one (the reels download button shipped broken in 4.1.0 after exactly that).
- **A capability check must ask the question the capability answers.** `hasPlayableVideo:` asked `getVideoUrl:` while
  the download behind it asked `getBestVideoUrl:`, which also parses the DASH manifest — a video whose only rendition
  lived there was refused by a test the download would have passed. **"Can I do this now" and "what is this" are
  different questions**: a repost's `IGMedia` is a stub (`IGRepostModel` carries a `mediaId` and no media object; the `IGMedia` is built with `-initWithPk:` and
  `-needsFetch`, `-needsMediaFetch` and `-coverPhotoDidPartiallyLoad` are its own accessors — the cover arrives before the renditions), its
  `NO` was read as "therefore a photo", and the cover was saved. Ask the kind separately (`mediaDeclaresVideo:` — duration, DASH manifest or `mediaTypeEnum`, any one sufficient).
  **A non-nil object is not a working object** (`IGMedia.video` is a hollow `IGVideo` for photo posts); when an object
  accessor comes back hollow, ask whether the raw dictionary still has it (a story's `video_versions` /
  `video_dash_manifest`).
- **A gate that cannot identify its target must fail toward not intercepting.** YouTube's `-hasOfflineButton`
  (`B16@0:8`) answers "which button is the download button" where every frame, subview index, icon enum and localised
  title has been wrong on some build — ask the class. **A correct principle enforced in the wrong place removes working
  features**: "saving the wrong video is worse than none" is right at the *save*; applied to the TikTok *button* it
  removed the button. Refuse at the irreversible action, never at the step deciding whether the user can reach it.
- **`%orig` is never captured in a block; the replacement is a replay** — raise a flag and re-send the same selector so the
  hook passes it through. And **a confirmation that cannot be presented lets the action through** ("ask me first" must
  never become "liking is broken").
- **Refuse the irreversible action, never the machinery.** Feeding nil into Watch's state machine
  (`-setUpdate:`, `-handleManagerState:update:error:`) crashed the app — nil-messaging is safe, the code after it is not.
  The hold refuses `-downloadAndInstall:` / `-install:` instead. And refusing an asynchronous call is not withholding its
  answer: a swallowed `-scanForUpdates` is a spinner that never stops, so the answer is replaced (`%orig` with a nil update).
- **Adding and removing are different operations, and a hook that works is evidence about the direction tested.**
  `-isExcludedFromTabBar` put Communities and Profile into X's bar but could not take Spaces out: it is consulted
  while composing the set of tabs X *could* show, so a saved bar wins; removal happens at `-setTabViews:` matching each
  `T1TabView` on `scribePage` (`audiospace`). **Ask which surface the user is looking at before choosing a lever** —
  "Hide Spaces" moved tabs for two releases while the complaint was the row of live rooms above Home.
  A switch answered 784 times and ignored is not the gate (`voice_rooms_consumption_enabled`;
  `ios_tab_bar_default_show_communities` was asked twice and `default` is the tell). Counter-on-the-wrong-path again:
  "no search history" emptied `TTSSearchTypeaheadViewController` while the row was drawn by its child
  `TTSRecentSearchTypeaheadViewController`, and a history is queries **and** users (`recentUsers`, `recentUserIDs`) —
  refuse the write (`-storeRecentSearchQuery:`, `-storeRecentSearchUserID:` — takes `q`, a long long, read from
  `v24@0:8q16`).
- **Two switches for one intention is a bug even when both work**, and adding features in bulk is how it happens (X 0.17.0:
  a blunt hide-every-`T1UserRecommendationView` switch beside a timeline filter that recognises the view model; a view-count
  feature beside a hide-the-button switch). Keep the half that knows what it is looking at, prefer answering the app's own
  question over hiding a view (a hidden button leaves its space; a count never drawn leaves nothing), and delete the
  preference with the row. **Named features and hand-set keys are two maps**: features contribute a map recomputed from
  scratch on every change, the hand-set map always wins, and turning a feature off is a recompute.
- **A limit enforced in two places is two limits, and they applied in the wrong order.** YouTube's tab bar holds six
  (`itemView1`…`itemView6` — structure, measured, not a number we chose); both our tabs were appended before the arranger
  ran and each refused at six, so History took the sixth slot while the `+` was still in the array. The cap belongs to
  whichever step also *removes*; **the intermediate count of an add-and-remove pass is not a real count.** A feature that
  adds an item to a fixed-size list belongs in the screen that manages the list, not in a switch beside it.
- **One container, two payload kinds**: `YTIPivotBarSupportedRenderers` holds a `pivotBarItemRenderer` *or* a
  `pivotBarIconOnlyItemRenderer` (the `+`); asking for the first returned nil, read as "no identifier". YouTube's
  `-yt_pivotBarItem` answers either. **A nil from a field lookup means the field is absent, never that the object is empty.**
- **A fallback that covers for a fault turns a bug into a cosmetic complaint.** YouTube's floating download button fired on
  *any* failure to build the tab, including 1.24.0's own bug, so "the downloads became separate" and "the tab is missing"
  were both true. Deleted, not narrowed. Ask of any fallback what it would look like if the primary path had a bug — and
  **whether it fires at all** (a refusal once promised "the video is being handed to you instead" while no share sheet was
  ever presented). A fallback only reachable when the primary succeeds is not a fallback (TikTok's JPEG re-encode needed
  `UIImage` to have decoded the bytes, which is exactly when it fails; `ImageIO` decodes what `UIImage` declines).
  A fallback for an unlikely case that becomes the path for the only case needs a counter (X's open-in-Safari read
  `valueForKey:@"initialURL"`, nil every time).
- **Where a feature is armed from is part of its gate.** YouTube's hold-to-save was armed below SponsorBlock's own
  preference check *and* below a `return` taken whenever a video id could not be read — dead for eleven releases for
  anyone with SponsorBlock off. **A gesture that cannot go missing can still be in the way**: YouTube puts hold-to-speed-up
  on the same picture and ours answered YES to simultaneous recognition. Placement robustness and placement correctness are
  different questions. (Hold-to-save was then replaced by YouTube's own download button, 1.26.0.)
- **Fixing a helper turns dead code live.** `SCISafeValueForKey` answered nil for every protobuf class until its fix, and
  `YTPivotBarView -setRenderer:` reads YouTube's items through it **while the bar is built during launch** — a block dead
  since written woke up and the app stopped launching. After changing shared code ask **what starts running that was not
  running before**, and grep the callers, not just the tests. The last thing changed is the first thing suspected, which was
  wrong here: an ordering by recency is a heuristic, the switch that isolates it is the evidence.

### 4.3 A tweak may cost a feature; it may not cost the app

- **The launch is the one part of a process a tweak must not be inside.** YouTube's tab bar is changed from
  `-setRenderer:` (called while the bar is built, with the watchdog counting). It is now applied on the first
  `didBecomeActive` by calling the same method again with the renderer it was handed — not for correctness but for
  *recoverability*: the same bug a second later costs a tab in front of somebody who can switch it off.
- **Work done on a layout path must be free the second time.** A launch that hangs with no crash is the signature of work that
  re-arms itself: `-topControls` (a getter YouTube calls while laying out) did `-bringSubviewToFront:`, two localised
  `stringWithFormat:` and a diagnostics write per call; a constraint constant was written from `-layoutSubviews` measured
  from the row the view sits in (so our change moved the measurement — writing a *child's frame* settles in one pass);
  `-setImage:forState:` invalidates layout even when the image is identical (compare against images held in statics, not an
  `NSCache` whose eviction restores the loop). `setNeedsLayout` inside `layoutSubviews` schedules the next pass rather than
  recursing, so the symptom is a main thread that never goes idle. First question for any hook on `-layoutSubviews`,
  `-didMoveToWindow` or a getter used by layout: what does it do on the second call?
- **The launch guard** watches for `didBecomeActive` and, eight seconds after the tweak loads, stands every expensive hook
  down for the session and says so on the diagnostics page; **its timer is on a background queue**, because a main-queue one
  cannot fire while the main thread is what is stuck. `make NOHOOKS=1` builds a YouTube dylib with no hooks at all, to
  separate a hook's installation from the dylib's mere presence. **A build that launches once has not fixed an intermittent
  fault** — the diff between a hanging and a launching build was diagnostic marks alone.
- **A cost proportional to data you do not control is a fault waiting for a quiet day.** `-description` on a protobuf is the
  whole subtree as text; YouTube's ad filter and diagnostics described every section on the first home response, on the main
  thread, while the logo was up, and the responses came from Google and grew. Described once, carried to diagnostics, with a
  120 ms budget per batch past which the rest passes unexamined and the report counts how many.
- **A list of layout names is a list of the ads that already got through** (`video_display_carousel_button_group_layout`;
  the ad returned as `video_display_button_group_layout`). Prefer what the server attaches to something it charges for
  (`ad_slot_logging_data` beside `slot_data { type: SLOT_TYPE_IN_FEED }`) — **and measure it before trusting it**: 0.20.1
  emptied the home feed with a substring that was too broad; the marker matched one section in sixty-six.

### 4.4 Diagnostics

- **A diagnostic that reports the last event instead of a tally is not a diagnostic.** TikTok's `+lastAttemptState` read
  `every chain failed — -video answered nil` for three releases while resolution worked (it runs on every feed model, most
  asked before video data is populated) — two releases chased selector names that were already right. **Count attempts and
  successes separately, name the chain that won, and show the last failure only while nothing has succeeded. When a report and
  an observable behaviour disagree, suspect the report**, and read every number for whether it is a tally or a snapshot.
- **Count the thing that is supposed to have happened, not only its result.** An install-attempt count of **zero** exposed
  YouTube Music's download installer, commented out since 0.8.4 as a crash suspect and never un-commented after the real cause
  (an `iconType` the app has no case for) was fixed — every later report was internally consistent and described code that
  could not run. **A feature suspended as a suspect must be returned to duty when it is cleared.** Constructions counted as
  views are built answer "is the class live" with nobody tapping.
- **A diagnostic is not what a variable holds, it is what reaches the page.** Setting a state is not reporting it; a counter
  written out only on the success branch moved a number nobody could read (YouTube's tap hook); a record written into another
  feature's slot (the save button recorded through the SponsorBlock marker line) hid a surface for eight releases; a report
  written once from `%ctor` contains only launch-time counters (Watch). **A counter on a path that is not the path** reads
  working code as broken (TikTok's watermark counter sat on the setter; the getter did the work) and broken code as working.
  Before believing a zero, check the counter sits on the path that executes.
- **A copyable report and the screen it mirrors are two lists**, and a row added to one is silently absent from the other
  (TikTok's gear ladder went into the table; the report the user sent never had it). Anything added to one belongs in both.
- **A diagnostic that does not date itself will be read as current** — TikTok's "last save attempt" carried the identical byte
  count across three reports and nothing had happened at all. Print state from the object that kept it, not from the last thing
  that touched a global; a row set by every call describes no call (commit on success only).
- **Blank is not wrong, and "blank" names a stage.** `Last download treated as: —` proved the Instagram downloader was never
  entered (it records a kind on *every* branch) — nobody had suspected that stage. "Saved 0 of 1" is a count, not a cause:
  count the download, the decode and the library refusal separately and keep the first real error. A quality number is not a
  diagnosis ("it saves 720" has two causes): report every gear offered with the chosen one marked. A description of a fault is
  evidence; **a picture of it is proof** (X's mirrored post-to-image: ask for the artefact before theorising).
- **"Is verbose logging on" is asked by the thousand and answered no, so it is asked cheaply.** Every `SCILogV` used to read the app's preferences to find out (410 call sites, on hook paths the app runs by the thousand; about 320 ns each, measured on this Mac); `shared/src/SCILogGate.h` keeps the answer and asks again at most every two seconds (35 ns). The launch line each tweak wrote to the system log on every start is `SCILogV` too: whether the tweak loaded is answered by Settings and the diagnostics.
- **A diagnostic that writes itself is a cost paid by every phone for a fault almost nobody has.** YouTube's report was rebuilt
  in full and written at every launch, every launch milestone, every captured video and every feed batch. **A report is
  written when somebody asks** (Settings › General), plus the one case it exists for: the launch guard tripping. Audit rule for
  any new diagnostic: *what writes it, and how often?* Every file that can be written has a ceiling and says so inside itself
  when hit (1 MB for reports; NextUp's log **128 KB per process**, because seven processes write one file each and the total
  is the number that matters). `NSLog` is a line per event in the system log, so per-event ones sit behind a switch that is
  off by default (Spotify's did not). A diagnostic must also be **free on the path it is watching** (the launch trail took a
  lock on every mark of a hook that runs thousands of times; it is one atomic read now).
- **A diagnostic that fails in SpringBoard takes the device down.** Watch's domain probe sent messages to private classes
  inside SpringBoard and one branch trusted `-copyKeyList` to return an array by its name — an unrecognised selector there
  is a phone that will not boot to a home screen. Such probes are **off unless switched on** and do not switch themselves off
  (a switch that resets itself is a switch that lies).
- **Fixing a pipeline starts by measuring each stage.** The quality picker was fixed three times against the wrong stage; the
  bug surfaced once it reported `raw → parsed → deduped`. A filter loop that only adds from inside itself cannot be asked for
  "everything" — an optional predicate needs the empty case written (the accessor dumper returned nothing for an empty keyword
  list, which reads as "no accessors").
- **A ceiling measured on one model is a measurement of that model.** (YouTube Music's translation cap was 8192 from a bill with no
  thinking in it; Opus 5 thinks by default and Opus 5.5 always does, and thinking counts toward `max_tokens` — it is 32000.)

### 4.5 Layout, UI and right-to-left

- **A recycled cell is never removed from its window**, so `-didMoveToWindow` fires once for its whole life. X's buttons
  appeared on the first screenful and nowhere after. The bind point (`-setViewModel:`, `-configureWithViewModel:…`,
  TikTok's `-configWithModel:`) fires on first use and every reuse; keep `-didMoveToWindow` only as a fallback. A badge or
  button is toggled (built once), and placed in `-layoutSubviews` **only when its frame moved**.
- **A constraint built from `bounds` at construction time is built from zero**; an autoresizing mask applied while a bubble is
  zero wide keeps the badge outside it for good; an autoresizing mask measures against the superview's bounds, which move on a
  scroll view (a `PSListController`'s view *is* its table) — four-edge constraints work on every surface.
- **A button placed beside somebody else's is placed by their numbers, and each is a way to be wrong.** Anchor to the control
  that *changes*, take size only from a real `UIButton` of plausible size (not a 96-point container), convert every frame into
  the coordinate space you are placing in, and write it on the signals the overlay actually re-lays out on. **Write
  "leading/trailing", never "left/right"** (UIKit mirrors the row in RTL; use `effectiveUserInterfaceLayoutDirection` of the
  measured view). A button the user places is stored as **two fractions of the room it has**, clamped everywhere, never
  points (X's draggable save button: 2,879 harness checks, and a mutant with the clamp removed fails thirteen); a layout pass
  never moves it while a finger is on it; a pan's translation starts at *recognition* (~10 pt in), so follow from the
  touch-down point; `-shouldBeRequiredToFailByGestureRecognizer:` YES for *every* recogniser made drag and tap wait for each
  other (YES only for recognisers on other views). Index 0 of a container is the one position that requires nothing to be true
  about its contents (searching "after the last interaction view" is as many positions as the container has shapes).
- **A button added to an arranged-subview stack is swept out when the app rebuilds it** — a rising add-count with nothing on
  screen is the signature (X's `ImmersiveActionsStackView`: eleven adds, never visible). Suspect the container rebuilding its
  children, not that placement is nearly working. Prefer a surface that lays out by hand (X's
  `TTAStatusInlineActionsView` — drawn under a timeline post *and* over a playing video), a frame this code owns (TikTok's
  cell, not its rails), or — best — **adding a renderer, not a view**: YouTube's action row, tab bar and pivot items are
  built by YouTube itself from protobuf entries (`YTISlimMetadataButtonSupportedRenderers…buttonRenderer` →
  `YTIButtonRenderer{text, targetId, icon}`), so metrics, collapse and scrolling are the app's; `targetId` makes the tap
  unambiguous (a string this project wrote, not a localised label). The icon is still painted afterwards because `YTIIcon`'s
  enum is not readable from the binary. **A view in an array is not a view in a hierarchy** (a button appended to what
  `-topControls` returns had no superview; the report said "made and handed to its layout" — counting creation is not
  counting placement).
- **The safe area describes the device, never the app's own bars.** YouTube Music's Downloads heading vanished under the app's
  header; measure the app's chrome off the views by shape and take whichever ends lower. When the **third fix for one symptom
  is the same kind of fix, change what you are adjusting** (five `contentInset` fixes undone; a plain controller with a table
  *inside* gave a frame to place). `UITableViewAutomaticDimension` does nothing without `estimatedRowHeight` — TikTok's rows
  overlapped without it, and YouTube Music's added line simply never appeared (same missing property, opposite symptom).
  A scroll view has no height of its own (pinning content to its edges sets `contentSize` only — a card collapsed to an empty
  box until the scroller asked to match its content at less-than-required priority). Take the surface you already have (the
  presenting controller) — `keyWindow` is not something to search for inside Settings, and a lookup that fails quietly is worse
  than one that throws.
- **Settings screens:** a registry, not indices — a row carries its own title, key and action, a section's length is
  `rows.count`, sections register in `+load` (X's five section constants, seven row constants and a `switch` per section crashed
  the YouTube Music screen when a fourth list was added); a control that governs what is below it belongs above it; a section
  that builds no rows is not drawn. A `PSListController` that overrides `-specifiers` must assign `_specifiers` itself (the page opened black otherwise); a radio group is `PSSwitchCell` rows, not a `PSListItemsController` picker (a private class never confirmed to compile against the pinned SDK — this project does not ship a guess at private API it has not built once); a
  specifier list is **edited** (`-setProperty:forKey:` + `-reloadSpecifier:`), never rebuilt or removed from; a
  `PSTitleValueCell` asks for its value through the get selector (rule 24); `cellClass` takes a Class, not a string. Fourteen
  diagnostic rows among six switches is two screens interleaved — diagnostics sit one row away. A system `UIAlertController`
  over TikTok's feed reads as an error from the app; the tweak's own sheet (`SCITTSheet`, a view in the key window) makes a
  question look deliberate. A control that cannot help a user and can only confuse one is not worth its row.
- **Right-to-left is layout, and several bugs exist only on an Arabic phone.** Rendering a view into an image context
  re-lays it out with no window and no traits, so it resolves left-to-right (`-drawViewHierarchyInRect:afterScreenUpdates:YES` asks for that re-layout by definition, `-renderInContext:` does not; the BOOL the `NO` form returns was being discarded): X's post-to-image came out LTR *and* with the
  photograph mirrored (`@SaudiDCD` read `DCDibuaS@`) — UIKit mirrors with a transform that `-renderInContext:` does not
  apply, bitmaps are stored pre-mirrored; the correction is measured (convert two bounds points to window coordinates), so a
  build that stops mirroring gets none. A Latin run and a date on one Arabic line merge into nonsense (bidi reads the id and
  digits as one LTR run) — `SCIRun()` wraps in FSI…PDI; `NSDateFormatter` follows the **system locale** while a screen chooses
  its language from `preferredLanguages` — two settings, so tell the formatter and wrap date and count. A Latin field on an
  Arabic phone lays out RTL and a pasted token reads back reversed — force LTR on every field but a name. **A localisation
  list is a layout decision**: declaring `CFBundleLocalizations` as `ar, en` made an English phone lay the whole app out RTL.
- **A UI bug reported in words is a UI bug being guessed at.** Compile the pages into a throwaway simulator app and look: the
  licence plans card (collapsed scroller), the admin app's seven screens (six faults), the redesigned licence screen (cards the
  same white as the background, a date in two numbering systems) all answered in one look. The simulator is the cheapest tool
  here for anything drawn on a screen.
- **Zero means different things**: a licence's `until = 0` is lifetime, a last-seen of 0 is *never seen* (a shared formatter
  printed ∞ for both). A sentinel needs **one function that understands it** (`isLive`, `isLifetime`, `termOrder`) — three
  places compared one field and one was fixed ("0 valid of 3" on a panel of lifetime licences). Absent keeps, empty clears
  (`body.x === undefined ? existing : clean(body.x)`, not `|| existing`). **When a field appears twice, the editor and the
  display are one change** (an editor wrote `note` while the row drew `name || note`: a save that works and looks discarded).
  An absence answers nothing: the free-week row, hidden once a licence existed, read as a broken button — grey it and give
  the reason. A control that cannot do anything is not drawn (no contact number → no paid rows).

### 4.6 Preferences, sandboxes, identity

- **A sandboxed app asking cfprefsd for another application's domain is answered with nothing, not an error**, and a sandboxed
  *write* is **redirected into the app's own container and reads back perfectly** — so "did my write come back" verifies the
  wrong thing (Watch's report, the licence identity). The plist is read directly (`SCIPanelGate`), CFPreferences tried first;
  the jailbreak prefix comes from `dladdr` on this code's own address (the only way on roothide, where it is a different random
  directory per device); `SCIPanelIsInstalled()` reads the panel's own preference **file**. The report travels as a file the
  sandboxed app writes in its own container and SpringBoard copies into the shared domain.
- **A path derived from where a file *used to* be installed is a guess; the package answers it.** NextUp's libSandy fallback
  searched its own path for `/usr/lib/` (upstream stages into `<jbroot>/usr/lib/TweakInject/`); Theos stages this package into
  `<jbroot>/Library/MobileSubstrate/DynamicLibraries/`, so every lookup was denied — readable from this machine by unpacking
  the published `.deb`. A ported tweak inherits its upstream's assumptions about its installed layout, and the same
  derivation existed twice with only one copy right (a comment claiming two things match is not a check that they do).
- **The per-app switch is opt-in: absence reads as *off*.** `com.albrhi` carries five app tweaks, so reading silence as
  consent would modify apps the install never asked about; nothing is patched until asked, and the panel footer says so. The
  master switch defaults **on** (that answers "has the user pulled the handle"). Value lives in the panel's plist (dpkg leaves it
  alone on upgrade). Three places answer `app_enabled_<bundleid>` in three processes — `SCIPanelGate`, `SCIPanelRoot
  -isOnForSpecifier:`, and a tweak's own detail page — grep it before changing the default; sub-feature keys stay
  default-on because they sit inside a tweak already opted into. A tweak whose shape is not one-tweak-one-app uses its own master
  switch as the gate (Watch refused forever because the question had no answer), and the panel's `SCIPanelGroup*` keys collapse
  a multi-process filter to **one row**; `SCIPanelHidden` in a filter says "not Albrhi's page" (without it `SCIPanelScan` draws
  a row per process — "SpringBoard", "Music", "Spotify").
- **`SCI_SELFCONTAINED` builds answer the gate differently**: a standalone dylib injected into an IPA has no panel (a
  jailbreak package), so its switch could never be turned on and the opt-in reading would refuse forever — every hook standing
  down on every launch, which a real report of "nothing works, not even the welcome screen" turned out to be. It answers YES and
  asks nothing. `SCIPanelAllowsThisApp()` is otherwise answered once and kept (a cross-process preference read on a layout or
  playback path would show), so a changed switch takes effect when the app is next launched, which the panel says.
- **A device identity read from the hardware is entitlement-gated per process** (`MGCopyAnswer("SerialNumber")`: Settings sees it,
  a sandboxed app does not — one phone computed two fingerprints). It was learned building the licence layer; nothing here
  reads such an identity any more, and a feature that wants one should expect the same.
- **A page that ships in another package is missing whenever that package is not.** NextUp and Watch have their own preference
  bundle and Settings row (a Theos `SUBPROJECTS` bundle; a space-separated `TWEAK_NAME` builds two dylibs, not a bundle), with
  `src/Settings` pruned from the dylib's `find`. Nothing needed migrating because both already wrote into their own domains
  (`com.yves.nextup3`, `com.albrhi.watch`) — the coupling was the bundle, not the data. Shared furniture lives in
  `shared/src/Prefs/`, compiled by every bundle from one place.

### 4.7 Toolchain, Logos, Theos and shell gotchas

- **Logos `%orig`** must sit alone on its own line inside a full block (`if (x) { %orig; return; }` breaks). With a `%group`,
  `%init` is needed. A hooked class needs an `@interface` if you touch its properties or send it any message. **A `%new`
  method's parameter type is pasted into `@encode()`**, so `__unused` there is a `-Werror` failure (rule 19).
- **`FINALPACKAGE=1`** is set in `build.sh`; without it every published build carried debug symbols and a `-1+debug` suffix.
- **Rootless and roothide have separate identities**; `build.sh <tweak> roothide` swaps the id/name **derived from that tweak's own
  `control`** (matching literal ids with `sed` silently does nothing for a second tweak) and restores them via a `trap`.
- **A space-separated `TWEAK_NAME` builds two binaries; `$(TWEAK_NAME)_FILES +=` builds one badly-named variable** — use
  `$(foreach T,$(TWEAK_NAME),$(eval $(T)_FILES += …))`, **with a literal trailing space before the closing paren** (rule 9 reads
  `-I(\S+)` and `-I$(ROOT))` swallowed the paren into every include root). **A tab in column one of a makefile is always an
  attempted recipe** — it went unnoticed because neither `SIDELOAD` nor `SELFCONTAINED` is set by an ordinary build, and
  tripped on the first sideload CI step.
- **Swift/Orion** (Spotify): `orion_init()` is not called for you (the first build linked, loaded and installed zero hooks;
  without a constructor the dylib has no `__init_offsets` section); `-runtime-compatibility-version none` or it does not link
  (a force-load of `swiftCompatibility56` the pinned 16.2 SDK lacks); **SwiftUI cannot be compiled against that SDK** (its
  `.swiftinterface` is Swift 5.7.1, the toolchain 6.3.3 refuses to rebuild it — any ported SwiftUI file is out); **a missing
  `-D ROOTHIDE` chose a different code path** (a conditional compiled out is not one you can see — read upstream's makefile);
  ungrouped hooks activate at startup before any gate (the clean-share-link crash: eleven of fourteen hooks named a group, the
  three that did not were the whole fault — count the hooks against the groups).
- **An XML comment cannot contain `--`** (rule 18) — verify a `.plist` edit with `plistlib`. `control` descriptions cannot leave
  a parenthesis open at a line end (rule 20). A maintainer script's executable bit is read from the git index (rule 21): this
  repository was developed on Windows once, where `chmod +x` is a silent no-op.
- **Never write shell/Python heredocs containing `\n` inside string literals** — the escape becomes a real newline and Objective-C
  has no multi-line strings (it corrupted source files five times, once in the commit adding the rule). Use the editing tools for
  source; if a script must, `assert` every substitution **and re-read the file** — a half-applied script prints its success line
  anyway (once the header landed without the implementation; once `CLAUDE.md` stayed untouched while the commit claimed it had
  changed). **Run scripts before shipping them**: three CI failures in a row were shell one-liners never executed once locally.
- **A jailbreak-detection bypass hooks the primitives a detector calls, not the detector** (Shadow-shaped: `%hookf` on
  `stat`/`lstat`/`access`/`fopen`, `-[NSFileManager fileExistsAtPath:]`, `-canOpenURL:`, `getenv`, each lying only for a real probe,
  path list anchored at the start — never a substring match on "cydia"). `open` is left unhooked (variadic: a two-arg hook drops the
  mode on every real `O_CREAT`). Every hook is grouped and `%init`-ed from the `%ctor` after the panel gate, so "off" means no hooks.
- **A comment that was right when written is not a check that it still is.** (Watch's gate comment said SpringBoard is not sandboxed —
  true of SpringBoard; the tweak had stopped being only SpringBoard three releases earlier.) **A provider flag one implementer ignores
  is a feature off for that provider** — grep every implementer of a protocol parameter, not the one being edited (YouTube Music's
  `expectJSONMode` became `json_object` for OpenAI and `responseMimeType` for Gemini but was ignored by the Anthropic client, whose Messages API has only `output_config.format` with a schema; callers now pass a schema through `YTMULLMCompleteJSON`, sent to Anthropic's own
  host only because the base URL is user-configurable, and the tolerant parser stays while any path reaches it). Prompts that shout ten
  times in twenty lines say nothing ten times; what stays is the guidance only the author knows and "never write or complete lyrics".

### 4.8 Logos house style — the `ios-logos-tweak` skill

`.claude/skills/ios-logos-tweak/` holds PoomSmart's skill (github.com/PoomSmart/ios-logos-tweak, MIT, commit `8d9f6e1`, 2026-10-31)
**copied unchanged** under an Albrhi block that says what applies here. It is generic Substrate/Logos style and says nothing about
rootless or roothide — there is no flavour-specific rule in it to adopt, and none in this repository's hook code either (§4.6: the
flavour is Theos's choice at stage time and `dladdr` at run time, never a path in a source file). **Read it before writing a hook.**

- **Taken as written and enforced.** `%new(typeencoding)` always written out (rule 27, `tools/logos-new-encodings.py`; 55 methods in
  Instagram, YouTube Music and YouTube were bare until 2026-11-01);
  `MSFindSymbol(MSGetImageByName(path), …)` and never `NULL` (rule 28); Logos for every hook whose class and selector are fixed;
  `.x` unless C++ is needed; one `%hook` per class per group; `%property` for new state.
- **`%init(Class = objc_getClass(…))` for classes whose name moved is how this repository already worked** — Instagram's
  `SCIResolveClass` finds the Swift-mangled name and the hook is `%group`ed and `%init`-ed with the resolved class
  (`%init(Group, IGFoo = resolved)`), and the plain name is asked first, so a build that still has it behaves exactly as before.
  The 450 check (`docs/investigations/instagram-450-check.md`) listed 31 renamed classes as unbound. An earlier line here answered that
  25 were already bound because the source calls `SCIResolveClass` for them; **that was false until 4.11.1: the resolver matched no Swift
  class at all** (§5.1). `objc-diff --check` cannot see a `%init` rebinding, and reading the source cannot say the lookup succeeds.
- **Overridden, each for a measured reason** (the skill's own text stays unedited below our block): runtime `class_getInstanceMethod`
  **and encoding** checks instead of "the OS floor guarantees it" (the floor is the *app build*); `objc_msgSend` casts taken from the
  runtime encoding where the signature is a guess about builds; `SCISafeValueForKey` / `object_getIvar` instead of `MSHookIvar` (§4.2);
  a few hand-written `MSHookMessageEx` installs that Logos cannot make conditional on an encoding.
- **Binding a renamed class is not the same as supporting it.** Of the five Instagram classes unresolved on 450.1.0 (`IGDirectMessageCell`,
  `IGDirectVisualMessageReplayService`, `IGDirectVisualMessageViewerSession`, `IGFollowController`, `IGStoryAdsOptInTextView`) the 450
  binary has the Swift class and **not the selector we hook** (`IGFollowController` has `didPressFollowButtonFromControlEvent` and
  `didPressFollowButtonWith:`, not `_didPressFollowButton`; the message cell lacks `configureWithViewModel:ringViewSpecFactory:launcherSet:`).
  Binding them would only make Logos *add* a method nobody calls, so nothing was bound; what is missing is a reading of what the new
  selectors do (a decompiler pass, §7), not a lookup.
- **Everything the skill asks for that a machine can read is in `tools/check.py` (27, 28) or `tools/logos-new-encodings.py`; the rest is
  this paragraph.** A reviewer of a hooking change runs the skill's checklist, then `python3 tools/check.py`,
  `python3 tools/logos-new-encodings.py --check tweaks`, `bash tools/run-host-tests.sh`, and for a new app build
  `python3 tools/objc-diff.py --check <build> --tweak tweaks/<x>`.

---

## 5. Per-app knowledge

What is true of each app and tweak that is not derivable from reading the code. Sections 4 and 6 hold the rules these
instances taught; here are the facts.

### 5.1 Instagram (`tweaks/instagram`)

- **Do not guess at class names.** A class dump says what *exists*, not what the app *renders*; two features were "fixed"
  repeatedly against classes never instantiated. **Settings → Diagnostics** reports what attached at runtime, its magnifier scans
  the live view hierarchy, its speech-bubble files a GitHub issue with the whole report — use it before writing a hook. Instagram is
  the one tweak still written the old way (hooks installed whether or not the method exists); the newer tweaks read the real type
  encoding off the device first and stand down on a mismatch. 4.2.0 attaches each of its new hooks that way, counts it and lists the
  absent ones.
- **Downloads** go through `SCIMediaDownloader` only. A reel item's `IGVideo` is a hollow shell (`hasPlayableVideo:` NO), and a story's real
  renditions live in its API dictionary (`video_versions`, `video_dash_manifest`; `+mediaDictionary:` / `+videoURLFromMediaDict:`,
  read through the existing ladder parser so AV1 still goes to the transcoder); the dictionary path runs *after* the object path
  fails, so nothing that downloads today can change. The story search is the story model handed to
  `-fullscreenSectionController:willDisplayStoryModel:` (a list of `IGStoryModernVideoView`/`IGStoryPhotoView` matched nothing on 439 while a same-generation reference still names them), then a widened view search that records every story-named class whether it
  answered or not. AV1 is decoded on the device with dav1d (`build-dav1d.yml`), HDR kept.
- **Story-seen hiding** (4.2.0) clears `IGStorySeenStateUploader`'s `_networker` field itself and restores it for the eye button;
  confirmed on 439 by the report saying `-networker: installed` beside `receipts blocked: 0` — which was truthful (§4.2).
- **Keep unsent messages** works on 410 (4.2.1: `3 · reason 0`) by emptying the removal before Instagram applies it: the removal
  arrives inside `IGDirectCacheThreadUpdate` (field `threadUpdates`; key `IGDirectMessageUpdateMessageKey { _subtype,
  _messageServerId, _messageClientContext }`). It is **marked** (4.2.2): a red trash badge placed from
  `IGDirectMessageCell -configureWithViewModel:ringViewSpecFactory:launcherSet:` (the reuse-safe bind point) by joining the held
  key's `_messageServerId` with the drawn cell's `viewModel.messageMetadata.key.serverId`. InstaPlus's six selectors do not exist in
  410; Regram 6.3 was read for architecture only. **A refresh removes them** (a pull-to-refresh reloads from the server), so 4.3.0 *asks first* — always while any are
  held, otherwise only with the `refresh_chats_confirm` switch — by hooking `IGDirectInboxViewController`'s `-_pullToRefreshIfPossible` (410) **and** `-pullToRefreshIfPossible`
  (newer; the warning had never fired on 410 because it was hooked on the wrong spelling), replaying the selector on confirm and ending the pull on cancel through
  `-refreshControlDidEndFinishLoadingAnimation:`; the duplicate-pull guard expires after ten seconds so a sheet that never presented cannot block refreshing for good.
  Unconfirmed whether that selector is ever called by something other than the user's pull (the inbox's `refreshControl:didReleaseWithRefreshControlState:` is an empty
  stub in 410) — the report counts which spelling fired and how many asks. **Not built:** hiding the reels *seen* mark (`/api/v1/clips/write_seen_state` still goes out).
- **The deleted-messages log** (4.4.0, `SCIUnsentLog`, screen `SCIUnsentLogViewController` under Messages) writes a row per held unsend — what was said, sender, sent and
  deleted time — to one bounded JSON file (600 rows, 768 KB) in Application Support. **The unsend arrives as a key with no text**, so text comes from remembering every message
  that passes through the same stream: `IGDirectMessageUpdate`'s `_insertMessages` and `_replaceMessages_messages`, read by ivar inside `SCIDefuseMessageUpdate` (memory only,
  2,500 messages, never written). Two shapes are understood because the stream's element class was **not** known from the binary: a typed UI message (`IGDirectText`: `-text`,
  `.message` → `IGDirectUIMessage` → `.metadata` → `.key.serverId`) and a published message (`IGDirectPublishedMessage`: `.metadata.serverId` / `.clientContext` /
  `.serverTimestamp`, `.content` whose variant ivars `_text_string`, `_media`, … name the case). `IGDirectUIMessage` is a generated model: its fields (`metadata`,
  `quotedMessage`, `reactions`, …) were read by following `+internal_classInfo` to its table, not by guessing. Names come from `IGDirectThreadMetadata.users` as it passes
  (`_replaceThreadMetadata` on `IGDirectThreadUpdate`); unknown senders show their id. **A message that arrived before the launch and never replayed through the stream is logged
  without content and says so.** The first report's `insert element` line names the real element class — if rows have no text, that line is the next round. Not logged: the
  newer MSYS delete path (`deleteMessageDelta`), which is held back but has no row yet. 17 host tests: `bash tweaks/instagram/tests/host/run.sh` (mocks both shapes; cannot say which one
  Instagram really sends).
- **Reels auto-advance was removed in 4.9.7 (the owner, 2026-12-10): Instagram has its own**, found by him in the reels menu. Do not rebuild our own unasked. **In its place, a button (`ReelsAutoScrollButton.xm`, `reels_native_autoscroll_button`, off) in the reels column calls the app's own switch**, asked for the same day because the menu is several taps; a build without the engine gets no button. Not yet seen on a device. What was learned: the forced ObjC getters never reached 457's Swift code; its engine is `IGSundialAutoScroll -setUserEnabled:`, held in the feed controller's `autoScrollController` ivar; and each reel there has a sideways overlay scroller of its own, so "the nearest scroll view" is not the reels pager.
- **Measured against the decrypted 410.1.0 binary (4.6.0)** — `com.burbn.instagram_410.1.0_decrypted.ipa` is in iCloud Drive › Downloads (35,954 classes; `objc-classes.py --dump` 14 s):
  `tools/objc-diff.py --check` over this tweak found 8 hooks on selectors no class in the chain declares and 34 on classes 410 lacks. **Most are intentional per-version signatures** with a sibling that covers 410
  (`_applyThreadUpdates:` has three; ad hiding goes through `parsedObjectFromResponse:`, present in 410). Two were real and are fixed: **"disable view-once limitations" attached nowhere on 410**
  (`IGDirectVisualMessage` has no `-viewMode`; the value is `IGDirectPublishedMessageVisualMediaInfo -viewMode`, `q16@0:8`) and **the DM recipient recent-search storage has another initialiser in 410**
  (`initWithDiskManager:directRepo:userMap:currentUser:launcherSet:`). Both are installed behind a check that the class declares exactly that selector; **neither has run on a device.** A parser lesson: a
  Logos declaration wrapped over ten lines is one selector, not its first line (the first version of the check cried wolf eleven times on exactly that).
- **Link tracking (4.6.0)** — `strip_link_tracking`, off: `igsh`/`igshid`/`utm_*`/`fbclid`/`ig_rid` removed from Instagram's own addresses at the two doors a link leaves through
  (`UIPasteboard setURL:/setString:`, `UIActivityViewController`), so no Instagram class is involved. **Clean cache** keeps `albrhi-*` and every `<UUID>.<ext>` in Caches, because that folder also holds the
  download history and the finished downloads (found by reading where `SCIDownloadQueue` writes before writing the cleaner). 16 + 14 host tests.
- **Copy by long-press (4.7.6) — each attempt was fixed by the report of the one before, not by a better guess.** 4.7.1 put a recogniser on each `IGCoreTextView` and nothing copied; 4.7.2 moved it to the window (one per key
  `UIWindow`, the view found by walking the tree for an `IGCoreTextView` whose **frame** holds the point, because the class overrides `-pointInside:withEvent:`) and still copied nothing, but its ledger (Diagnostics, "Copy text by
  long-press": windows, presses, copies, misses **with the class chain under the finger**) said why in one report: every miss was `kept out by the exclusion list — IGCoreTextView ← UIView ← IGFeedItemTextCell`. The exclusion check
  walked **16 responders up** into Instagram's tab bar controller (`TabBar` is an excluded word); it now checks only the views around the text, up to its cell (`SCIOwnersOf`). **The harness had no tab bar controller above the list,
  which is why 4.7.2 "passed" there**: it has one now, and the old code was run first to reproduce the refusal. 4.7.3 copied captions on 410 **with the account name in front** (a feed caption is one string `<account> <text>`).
  4.7.4's rule — drop the first styled run when its font is clearly heavier than the next — **did nothing**, and the report said why: the 410 runs are `[0+6 w0.40 link][6+1 w0.40][7+69 w0.00]`, the account **and the space after it**
  are two heavy runs. 4.7.5 takes every consecutive run as heavy as the first (`SCILeadingNameLength`, first run ≥ 0.2) up to the first lighter one; whether a prefix is a plausible name is `SCICopyDropLeadingName` (host-tested; no
  whitespace inside it, a separator after it, something left). The harness now builds the string with that run shape.
  **Comments, third attempt (4.7.6, corrected in 4.7.7): take the text from the model, not from whatever draws it.** The 4.7.4 miss was `IGWindow@0→UIDimmingView` (the hit test at a comment is the sheet's dimming view). 4.7.5 searched the window
  **by position** for any text-drawing view and the report showed what that gets you: `_UITableViewHeaderFooterViewLabel`, 86 characters — a header label, not the comment (its text view is a Swift lazy var,
  `IGCommentCellContentView.commentTextView`, whose type ObjC cannot name). The model is ObjC: `IGCommentCell -bindViewModel:` (`v24@0:8@16`) is hooked, the model's text is read
  through `SCISafeValueForKey` and kept on the cell; at the press the comment cell is found **by position** (`SCICommentCellAt`, front to back, class name holds `IGComment`) and that text is copied, before any text-view search; a
  press on a `UIControl` inside the cell (the like button) copies nothing. The ledger line `comment cells bound: N (with text: M) · model class: X` says whether the hook ever ran (N), and whether the model had the shape
  assumed (M, X). **The first guess at the model was wrong, and the ledger line said so in one report** (4.7.6: `comment cells bound: 4 (with text: 0) · model class: IGCommentModel`): 410 hands `-bindViewModel:` an `IGCommentModel`, whose text is `text`; `commentText` is on the section view model, which is not what arrives. 4.7.7 reads `text`, then `commentText`, then `comment.text` (`SCICommentTextOf`), and the harness now uses a class named `IGCommentModel` with only `text`. **4.7.7 still copied the header label** (`comment cells bound: 6 (with text: 6)`, one press, `found by position under a dimming view`): the model was right and the cell was not found at the press.
  Reading: `IGCommentCell` has a `contextMenuDelegate`, so Instagram's own long-press on a comment (a context menu) puts a dimming view over everything *before our half second is up* and hides the view it lifts into the preview; a hit test
  then answers with the dimming view, a by-position search skips the hidden cell, and the nearest visible text is the menu's own table header. **That is an inference, not a measurement** — but it is reproduced in the harness (`-menu`:
  a dimming view after 0.25 s and the pressed cell hidden) where the 4.7.7 code copied nothing. 4.7.8 does not depend on it: `-gestureRecognizer:shouldReceiveTouch:` records the view the finger landed on **at touch-down**
  (`SCICopyTarget.touchDownView`), the comment cell is reached by climbing from that view, and a `UIControl` on the way (the like button) means no copy; by-position search is only the fallback when no touch-down view exists.
  Instagram's own menu still opens; the copy happens beside it.
  **4.7.8 copied nothing either, and its report moved the problem a step earlier than every fix so far:** `long-presses seen: 1`, that one on `IGTabBarButton`, with `comment cells bound: 5 (with text: 4)`. The comment presses never
  reached the window recognizer at all, so 4.7.5–4.7.8 were all repairs to a step that did not happen. Something inside the comments (most likely the comment's own context-menu gesture) takes the touch before a window recognizer
  can finish; **the cause is an inference**, but it is reproduced in the harness (`-menu -block`: a second recogniser with `cancelsTouchesInView` and a delegate refusing simultaneous recognition) where the 4.7.8 code saw
  `presses 0`. 4.7.9 therefore also **follows the touch itself** from `-[UIWindow sendEvent:]` (`SCICopyObserveTouches`, before `%orig`, only on windows the recognizer was attached to): a half-second timer from the touch-down,
  stopped by lift-off, a move over 12 pt, a second finger or a system cancel, each counted. Both ways call one `SCICopyHandlePress`, which ignores a second press within 1.5 s and 30 pt, so a screen where both work copies once.
  The ledger says which noticed it (`noticed by: recognizer N · touch timer M`) and what became of the touches (`touches followed … lifted early … moved away … cancelled by the system`). **Unverified:** that `touch.phase` seen in
  `sendEvent:` before `%orig` is the hardware's and not already cancelled when Instagram's menu starts; if it is cancelled, the last counter says so. **Lesson for this feature: when a fix does nothing, count the stage before it
  (did the press arrive?) before refining the stage after it** — the ledger had `long-presses seen` from 4.7.2 and it was read for the wrong number until the seventh report. **4.7.9 worked on the owner's phone** (copy of a caption and of a comment, "اشتغل النسخ حلو جدا"), and his screenshot of the comment menu (Reply with a reel, Add to story, Share, Report, Block) showed what to do next:
  **4.8.0 adds Copy to that menu** instead of copying by itself on a comment. The menu is built in Swift (`_TtC19IGCommentActionMenu19IGCommentActionMenu`, `-config` lazy) and its `UIContextMenuInteractionDelegate` is in no
  Objective-C method list, so nothing of Instagram's is hooked: `UIContextMenuConfiguration +configurationWithIdentifier:previewProvider:actionProvider:` is the one factory a Swift `UIContextMenuConfiguration(...)` reaches,
  and `SCICopyWrapProvider` wraps the provider only when the touch that opened the menu (`sciTouchView`, ≤ 3 s old, no `UIControl` on the way) landed on an `IGComment*` cell with remembered text; the action goes first
  (`menuByReplacingChildren:`). While the button is on offer (2 s), the by-itself copy for comments stays quiet (`press left to the button`), and is the fallback if the hook never fires. Captions have no menu and still copy on press.
  Ledger: `context menus built · Copy button added · tapped · press left to the button`. **Not seen on a device**; the harness builds the configuration through `SCICopyWrapProvider` because the Logos hook is not in the cut source.
  **4.8.1: a long press on a post's buttons copied nearby text** (the owner: the share button, "غلط هيك"). The 14 pt slack that finds text for a finger that missed it also reaches the like count and the caption, which sit a thumb's
  width from the action bar. A press that is not on text and lands on a `UIControl`, or on a view whose class holds `Button` or `UFI`, now copies nothing (`pressed on a control` / `pressed on a button or the action bar` in the ledger);
  `UFI` joined `SCICopyOffered`'s words, so text inside the action bar is excluded as well. Reproduced first in the harness with a `UIButton` and a plain `IGSocialUFIButtonView` under a caption (old code copied the caption from both).
  The real class names in 410's bar were not measured beyond what the report listed (`IGUFIButtonWithCountsView`, `IGSocialUFIView`, `IGUFIInteractionCountsView`).
   `IGCommentCell` is not in 450.1.0 under that name, so there the
  hook is inert and only the by-position search remains. The by-position text search under a dimming view is kept as the fallback; the 4.7.5 caption fix (heavy prefix) is separate and **not yet seen working on a device**: the 4.7.5 report's last copy was the header label, not a caption, and the owner did not say whether the account name was gone.
- **Instagram 456.0.0 (4.9.0, BETA, 2026-11-24) — what comparing 410 with 456 found, and what was never seen.** 456 was the newest build then (the vendor AltStore source of Rocket 4.27.2 ships it; 457 is measured below); its 52,806 classes were compared with 410 by `tools/objc-diff.py` and `--check`. **Instagram refuses a login from the simulator even without this tweak** (tested with the stock 456, the owner's own credentials: "wrong password"), so nothing below was exercised signed in. What it found: (1) **iOS 26/27 draws the tabs with a real `UITabBarController`** (`IGTabBarController -_installOrUpdateNativeTabBarController`, `IGNativeTabBarControllerCoordinator`), so every tab-hiding hook on the legacy path was bypassed; the filter is now on `-_nativeOrderedSurfacesForHorizontalSizeClass:`. (2) **A class that became Swift is silent unless it is bound through `SCIResolveClass`**: twelve hooked classes were unbound, and three of them had the selector (DM "seen", comment copy, inbox refresh). `objc-diff --check` cannot see a missing binding, so the question is asked per hook site: does the Swift class declare the selector we hook? (3) Methods lost their argument or were renamed (like/call/repost taps), moved to feature controllers (Shh), or gained initialiser arguments (feed playback, recipient search, story ads). Still open: reels refresh confirm, Instants gates, ~11 classes with no 456 counterpart. **The login refusal is the simulator, so verification needs the owner's phone**; `docs/investigations/instagram-410-to-450.md` and `rocket-4.27.2-ig456.md` hold the tables.
- **Sideloaded Instagram signs out at every launch (4.9.1, 2026-11-25) — the keychain, found by reading how Rocket's build avoids it.** The owner's report: with our dylib injected into an IPA, closing the app from the background logs out; Rocket's and RyukGram's builds do not. **RyukGram was not opened** (its licence forbids it, §2); Rocket was (owner-commissioned): `Rocket.dylib` takes over `SecItemAdd/CopyMatching/Update/Delete` (a rebind API with `replacement:name:`) and, for a generic-password query naming an `kSecAttrAccessGroup` that is not in the app's own list, replaces it with the first group the app holds. Instagram asks for its session by an explicit group (`FBKeychainSecureStore`, `pendingPrivateAccessGroup`, `unableToGetKeychainAccessGroup` are in the binary); a re-signed copy holds another group, the keychain answers `errSecMissingEntitlement` (-34018), the session lives in memory and is never stored. `Features/Sideload/SCIKeychain.m` (standalone build only) rebinds the four pointers in the app's own images, always makes the original request first and repeats it in the app's default group (found by writing a throwaway item without a group and reading its group back) only on -34018. Section «Keychain» in Diagnostics counts requests, refusals, repeats and successes: **if the logout persists with zero refusals, this was not the cause.** Host-tested on this Mac (pointer take-over and the retry, mutation shown to fail); **not run in Instagram or on a device.**
- **Signed in until the app is closed: the app group is the other half (4.9.3, 2026-11-25) — found by reading RyukGram, at the owner's explicit request.** The owner said twice that RyukGram may be read (their copy has worked for a week as a store install). §2's rule stands as written (its licence forbids it and is the author's to give); **what was read, so the next reader knows the extent:** only the strings, imports and class list of `RyukGram.dylib` (8.5 MB, from the TrollFools zip) and the names of what a re-signed copy needs; no code was copied. It showed: SecItem hooks and `SecTaskCopyValueForEntitlement`/`embedded.mobileprovision` reads, a device-identity pinning class of its own feature set (`+pinnedValueForKeychainQuery:`, spoofing; not needed), `sandboxReceipt` -> `receipt`, a "Hide TestFlight popup" switch, and **"Sideload fix" = `zxPluginsInject`** (github.com/asdfzxcvbn/zxPluginsInject, no licence file: architecture only, nothing copied). That library's whole job: force every `SecItem*` query to the app's own default group, **and** answer `-[NSFileManager containerURLForSecurityApplicationGroupIdentifier:]` and `-[NSUserDefaults _initWithSuiteName:container:]` (for `group*` suites) with a folder inside the app, plus stub `CKContainer` and `CKEntitlements`. The app-group half was the missing piece: Instagram keeps part of its state in `group.com.burbn.instagram`, which a re-signed copy does not hold. Instagram's hard-coded keychain team prefix is `MH9GU9K5PX` (seen in RyukGram's own diagnostics). `Features/Sideload/SCIAppGroup.x` does the folder and the suite, **only where the system answers "no container"**, standalone build only. **Not run in Instagram on a device; the simulator crashes in `FBGNVVistaPoint viewIsVisible` (a call through a null function pointer, from a Network path callback) with or without any tweak, so it cannot say.** Two things RyukGram does that were not taken: CloudKit stubs (no sign Instagram needs them) and always forcing the keychain group (ours repeats only after -34018).
- **"You're now using Instagram Beta" on a store build (4.9.2, 2026-11-25) — the receipt address.** Instagram takes itself for a TestFlight build when `-[NSBundle appStoreReceiptURL]` ends in `sandboxReceipt`; that is the case for TestFlight **and for every app not installed from the store**, a re-signed copy included (the binary names `appStoreReceiptURL` and `sandboxReceipt` and carries `IGCoreRootTestFlightNagPlugin`, `IGTestFlightBuildGate`, "You're now using Instagram Beta" and "Please update the app using TestFlight"). 457.0.0 is the **store** version (an iTunes lookup, 2026-11-25: 457.0.0 released 2026-11-23), so the message was false. Rocket's `Rocket.dylib` hooks `-[NSBundle appStoreReceiptURL]` for the main bundle and replaces the last path component; `Features/Sideload/SCIReceipt.x` does the same only for an address ending in `sandboxReceipt` (standalone build only). **The owner offered RyukGram for reading; not needed, and not opened (§2): its licence is the author's to give, not the owner's.** The crash that followed the message is not explained: no crash report was sent. The simulator's own crash of 456/457 at launch (a null in `FBGNVVistaPoint viewIsVisible` / `IGAnalyticsSessionIdProvider`, called from a Network path callback) happens with no tweak in the app. Host-tested (4 checks); **not run in Instagram or on a device.**
- **On the owner's phone (2026-11-25) 4.9.3 on Instagram 457.0.0 stays signed in and does not crash; almost no feature worked.** The owner's phone is an **iPhone19,7 on iOS 27.0.1** (read from the connected device; the "iOS 16.1" statements elsewhere in this file are from the phone he had before), connected by USB so `idevicecrashreport -k -e <dir>` pulls its crash logs with no step on his side, and `ideviceinfo` names the device. **What the crashes were** (11 logs, 17:50 to 19:47): `SIGABRT` from an uncaught `NSInvalidArgumentException` (`-[NSString hasPrefix:]` with a nil argument, in `FBDocumentsDirectory` / `StorageKit::getStashFile`) on `com.instagram.igdatauserdefaults.sync.queue.serial` -- Instagram's own shared-defaults sync, the app group; **the builds that crashed were the published 4.9.1 and 4.9.2** (the injected `Albrhi.dylib`'s `LC_UUID` in each log matched `Albrhi_4.9.1.dylib` / `Albrhi_4.9.2.dylib` of the releases) and **4.9.3 was never on the phone until the owner got it from an IPA built here with `tools/inject-dylib.py`** (its release run had failed in GitHub's own outage); with 4.9.3 the Diagnostics read: keychain 17 of 49 copy requests refused (-34018) and all 17 served by the repeat, 23 app-group folder requests answered with none and given ours, 9 group suites redirected, receipt rewritten once; the groups the signature does not hold are `group.com.burbn.instagram`, `group.com.facebook.family`, `group.com.burbn.family`; the app's own keychain group is `FL9UDQ5MTP.*` (a wildcard, the sideloader's team). **A log of the injected image's UUID tells which build was running: compare with `dwarfdump --uuid` of the candidates.** **The static analysis behind 4.9.0 was incomplete: Instagram 456/457 keep ~5,600 classes in `Frameworks/FBSharedFramework.framework` (`IGMedia`, `IGVideo` and the rest of the model layer are there), and `objc-classes.py --dump` / `objc-diff` read one binary, the executable.** Every "class missing" count made from the executable alone (including the ones in this file and in `docs/investigations/instagram-410-to-450.md`) is inflated; dump `FBSharedFramework` too and merge (measured 2026-11-25 on 457: hook sites **119 ok + 34 through a Swift twin ok = 153 of 260**; 52 on a present class whose selector is gone, 29 on a Swift twin whose selector is gone, 13 on no class, 13 on system classes). The sites that fail are mostly **initialisers and handlers that gained arguments** (`initWithReelStore:` -> `initWithReelStore:adPlatformToolbox:`, `_applyThreadUpdates:` -> `…appliedInMemoryBlock:`, `_didTapAudioButton:` -> `_didTapAudioButton`, `initWithLayoutSpecProvider:userLauncherSetProviding:…` -> `…userSession:mobileConfig:…`), each needing a variant written beside the old one; the Instants gates (`IGQuickSnapExperimentationHelper`) are gone from the class (it declares only `init`). **The download button is attached (feed `IGUFIInteractionCountsView`, reels vertical UFI) but "Media resolved on last press: Nothing found"**: `IGMedia` has `photo` and `video`, so the walk from the bar's `delegate` to an `IGMedia` is what breaks; the real object chain is not known (the bar's `delegate` is an `IGUFIButtonBarViewDelegate`; `IGFeedItemUFICell` implements that protocol and its own `delegate` is `IGFeedItemUFICellConfigurableDelegateImpl`, which has an `_media : IGMedia` ivar) and needs a runtime look at the press.
- **457 measured again with both binaries merged (4.9.6, 2026-12-10).** The executable and `FBSharedFramework` dumped and merged (59,155 classes), each hook asked through its Swift binding: 217 hook declarations answer, 50 do not, and most of the 50 are the older signature of a feature whose newer one is hooked. Added in 4.9.6 from the metadata alone, **none seen on a device**: call confirmation and headphone-unplug (argument dropped), the reels header (only a Swift bar is left; hidden, not removed), the message menu (`mobileConfig:` plus two handlers: voice-message save and the AI options, which until now were removed even with the switch off), the profile action bar (`isYourToolsEnabled:`). **Still dead:** disable Instants (the experimentation helper declares only `init`), the shh swipe on the new feature controller. **Left unhooked on purpose:** the Meta AI summary controller's new initialiser, because the old hook returns nil and a Swift caller may not accept nil. **The reels auto-scroll button works on the owner's 457 (2026-12-11).** Comment copy there needs `-commentForCommentCell:` on the section controller (asked through the collection view's `IGListAdapter`): comments are drawn by `IGCommentGroupTextCell`, which `-bindViewModel:` never reaches, so the older route copied the text view with the date in it. Short notices and download progress are one capsule of ours (`UI/SCIBanner`), not Instagram's toast presenter. **Holding the download button (4.9.9) opens a native menu** (save, save all, audio only, cover, copy link), built when it opens because the row is reused (`UI/SCIDownloadMenu` draws it, `InlineDownloadButton.xm` answers it, `Downloader/SCIAudioExport` hands sound to the share sheet since Photos cannot hold it). Looked at in the simulator; whether Instagram's own long press on a reel competes is not known. **Settings were redesigned in 4.10.0** (the owner's request): a header card that holds the language (auto / العربية / English, applied at once by rebuilding the screen), seven feature pages each registering a title, a one-line summary, a tile colour and an order (`SCISettingsRegistry`), then General, Help and About. Menu rows show the chosen value. Looked at in a simulator harness that compiles the real settings sources with stubs for the app-only classes. **The what's-new screen (`SCIWhatsNew.m`) is gated on `kSCIWhatsNewEdition`, not on the version string:** raise it by hand whenever the `wn_u*` rows are rewritten. It showed the same months-old list after every update until 4.9.8. **«Always play with sound» (`always_play_sound`, off) answers at `IGAudioStatusAnnouncer`** (in `FBSharedFramework`): `-isAudioEnabledForSoundBehavior:` and `-_deviceStateSuggestsAudioEnabled` (the one that reads the silent switch and volume, read in 457's disassembly) say yes and the listeners are told yes; it overrides «disable auto-unmuting». It applies to every video that asks the announcer, so a tap on the speaker may not stay muted. **Two false alarms a name-based check raises:** `%hook IGCommentComposer.IGCommentComposerController` works (the runtime resolves the dotted name), and `InlineDownloadButton.xm` binds its reels class by hand.
- **Removed in 3.1.4** (broken or redundant): liquid glass, teen icons, doom-scrolling limits, per-surface download toggles,
  long-press tuning, quality picker. Keep-deleted-messages came back as `keep_unsent_messages`. Do not reintroduce without a reason.
- **Known upstream crash, not ours:** on roothide Bootstrap, Instagram 442+ crashes when the profile picture is changed. Cut in half
  repeatedly — every feature removed, every hook installed with every setting false, **a one-file dylib that only logs a line** all
  crash; the same tweak merged by hand into the app does not. The loader is the cause; four releases of real fixes on that screen
  (a KVC probe running on every menu, a held reference to an Instagram object, an ivar read by name, sixteen list hooks rebuilding
  arrays) were each right and the crash was indifferent. Workaround: turn Albrhi off for Instagram while changing a picture.
- Date and time formats, OLED theme, accent colour, follow-back badge (`SCISafeValueForKey` with one confirmed selector, guarded),
  backup/restore, searchable settings: working. Settings open by **holding ☰** on the profile (or the home tab with quick-access on).

- **The Swift resolver had never found anything (fixed in 4.11.1, 2026-12-23).** `class_getName` answers a Swift class as `Module.Class`;
  `SCIResolveClass` decoded the `_TtC…` form the binary stores, so its index was empty and every hook bound through it without a
  hint did nothing: about thirty-five classes on 457, among them the story viewer the eye and save buttons sit on. Features that did
  work there were bound by a full mangled string. Every audit and report before this counted them as bound, because each read the
  source or the class dump and none asked the runtime. `tests/host/Test_Resolve.m` asks it, with classes `swiftc` built (a class made
  with `objc_allocateClassPair` or `objc_runtime_name` is not demangled and proves nothing). **A hook that answers an initialiser or a
  getter with nil asks `SCIIsSwiftObject` first**: waking those on a Swift caller is a crash. All of the woken hooks were compared with
  457's encodings; **none has run on a device**.
- **A selector being there is not a hook that fires on a Swift class** (4.12.0). Swift code may call its own class's method directly,
  past the runtime. The unsent mark is therefore drawn from the message cell's `-layoutSubviews` (UIKit always asks through the runtime),
  reading `-viewModel`; its configure hooks stay. Prefer a method UIKit itself calls on a Swift view.
- **4.12.0 also added**, none seen on a device: tappable addresses in captions and comments (`CaptionLinks.x`, a tap recognizer of ours
  on `IGCoreTextView`, the character asked of `-_tapIndexForTapAtPoint:size:inString:`, encoding checked); our buttons left out of
  screenshots (**off by default, unproved**; `UI/SCIShield`, `CALayer disableUpdateMask`: **the simulator hides nothing by any method**, only the property's presence
  on iOS 27 was checked); like confirmation on `IGUFIInteractionCountsView` and on the video overlay's `handleDoubleTapGesture:`.
  **Asked for and not built:** save a post in one tap past the collection picker, and opening Home on Following (their logic is Swift
  with no door found yet). "Mark a story seen only for yourself" is what `no_seen_receipt` already intends; whether the ring returns
  after a refresh is not known.
- **457 runs in the simulator, and the running app can be asked which hooks attached** (2026-12-23). iOS 26.5 runtime (iOS 27's has the
  same hole): Instagram wants `_MXSignpostMetricsSnapshot` from MetricKit, so after `tools/sim-install.sh` a stub dylib re-exporting
  MetricKit and defining it replaces that load command in the executable and in `FBSharedFramework`, then re-sign and reinstall. A probe
  dylib (`SIMCTL_CHILD_DYLD_INSERT_LIBRARIES`) asks for every `%hook` method whether its implementation is now inside the tweak's image:
  199 of 272 were; the rest were older signatures, gone classes, **and four plain `%hook`s on classes that are Swift now** (media picker,
  the shh swipe, two screenshot reports), fixed in 4.12.0. No login, so this says attached and nothing about behaviour.
- **457 measured again (2026-12-23), and the reader had been blind in two ways.** `objc-classes.py` did not read **categories** (`__objc_catlist`) — every `@objc` method a Swift extension adds — so working hooks read as dead; and `objc-diff --check` filed any method whose class chain left the binary as "probably the system's", which **hid that 457 presents a different story viewer**: `IGStoryViewerViewControllerSwift`, with the `willDisplayStoryModel:` delegate moved to `IGStoryViewerStoryPresentationHandler`. The eye and save buttons drew nothing for exactly that. Both tools are fixed; re-run `tools/audit-features.py` rather than trusting a list made before this date. 457's like, follow and call confirmations kept only some of their doors (the gone handlers are Swift-private now), and the reels pull-to-refresh has none, so that switch is drawn as unavailable (`Compat/SCIAvailability`). **None of it seen on a device.**

### 5.2 YouTube (`tweaks/youtube`)

**Downloading — three layers of history, one current design.**

- **SABR cannot be turned off from inside the app. Measured to the end — do not try again without new evidence.** Every format on
  21.30.5 answers with an empty `?cpn=` URL because the client asks a server-side controller for byte ranges. Two gates look like the
  answer and are not: `MLPlayerReloadContext -disableSABR` is never consulted on a first load; `MLOnesieRequestContext -bypassOnesie` is
  consulted 3–4 times per playback and forcing the getter, then the stored value via `-setBypassOnesie:`, still yielded 22 formats with
  no URLs *and stopped the HLS manifest arriving*. `content_length`, `init_range` and `index_range` arrive complete and only the URL is
  withheld — a server-side choice about which clients get plain files. Counting hooks stay in `SCIYTSabr.x`; the switch went in 1.12.0.
- **The direct route (1.34.0, `SCIYTDirect`, method from YTKACE, MIT) is first and confirmed on the owner's phone.** `VISIONOS` 1.02
  against `youtubei.googleapis.com`, `/guide` for a visitor id (cached a week), `/player` as JSON; **anonymous — no cookie, no account**
  (an earlier remark here that it risked the account was made without reading what the request carried). Only H.264 ≤1080p
  (`video/mp4`, `avc1`; **plus AV1 above 1080p behind `SCIPrefOffer4K`, off — see below**) and AAC LC (`mp4a.40.2`, not `isDrc`, default `audioTrack`) are offered — 1440p/4K are VP9/AV1 and would save and
  not play; `mp4a.40.5` is skipped. One entry per height, highest bitrate (the 60 fps copy where there is one). A chunk is the plain URL
  plus `&range=A-B` (8 MB, exact bytes with a plain 200), carried by `SCIYTParts`; the joined size is compared with the declared
  `contentLength` before anything is written. URLs carry **no `n` challenge** (checked by fetching a file). A video that needs a login is
  refused and goes to the playlist route; **a video that fails once is remembered for the session** and goes straight there
  (`+hasFailedForVideo:`). The report carries `direct:` lines (qualities, sizes, the writer's duration against what the sources claimed,
  or YouTube's own refusal). Checked on Mac with a 19 s clip, a 3:33 song and a 10:35 1080p60 film.
- **4K (1.35.0) is AV1, written untouched.** YouTube serves 1440p and 2160p only as AV1 (`video/mp4; codecs="av01…"`, itags 400/401, fragmented MP4 — the same container the
  route already reads) and as VP9 (WebM, which it cannot). `SCIYTFragments` reads the `av01` sample entry (width/height at body+24/+26, the `av1C` child verbatim) and describes it
  with `CMVideoFormatDescriptionCreate(kCMVideoCodecType_AV1, …, SampleDescriptionExtensionAtoms {av1C})`; `AVAssetWriter` passthrough on macOS 27 then writes a correct
  `.mp4` (3840×2160, 213.0 s, frames decoded at 0/1/100/212 s on this Mac, which has hardware AV1). **Unknown: whether the writer accepts AV1 on iOS 16.1** — the report's
  `AV1 description refused` / writer-refused line says. **The owner's iPhone cannot decode AV1** (iOS 16), so the file is saved intact but: never auto-sent to Photos (the row says
  so — Photos refuses it with an error code that explains nothing), and opening it in the Centre shows an alert with Share instead of a black player (the track's
  `CMFormatDescriptionGetMediaSubType` is checked against `VTIsHardwareDecodeSupported(kCMVideoCodecType_AV1)`). **On-device conversion to HEVC is the optional second switch (1.36.0, `SCIYTAV1Convert`, off):** `SCIYTFragments`
  exposes the parsed tracks (`SCIYTFragmentsInternal.h`: `SCIFTrack`, `SCIFSample`), each AV1 sample goes to dav1d (`apply_grain = 0`, threads left at 0, vendored static
  `libdav1d-arm64.a` linked into this tweak too), each picture becomes an NV12 buffer for `AVAssetWriterInputPixelBufferAdaptor` and **AVAssetWriter runs the HEVC encoder** (~0.075
  bit/pixel/frame), and the AAC is copied across untouched. **Decoding happens only when the writer asks for a frame** (`requestMediaDataWhenReady`), so memory is a few frames — unlike
  Instagram's transcoder, which holds every compressed sample (fine for a reel, half a gigabyte for 4K). Measured on this Mac with the 213 s 4K clip: 74 s, 5326 of 5326 frames, 3840×2160
  `hvc1`, frame at 100 s visually identical to the AV1; the iPhone figure is unknown and certainly several times slower. Two faults were caught by that test: a pointer into a memory-mapped
  file taken outside the block while the owning track object died (crashed in `memmove` in the sound pump — use the object *inside* the block), and **dav1d does not drain on the first empty
  ask when frame-threaded: that call arms the drain and the next performs it**, so stopping at the first EAGAIN lost the last frame (Instagram's `SCIAV1Transcoder` stopped the same way; fixed in 4.4.1). On failure the untouched AV1 is written instead; the screen is kept awake during the run (`idleTimerDisabled`) because the work needs the foreground.
  The row is labelled `2160p · HEVC` while the switch is on (the Photos rule and the cannot-play check read the real codec/label). Labelled `2160p · AV1` with a hint under the row; only heights above 1080 are offered, one per height.
- **`SCIYTFragments` reads the DASH files itself** (boxes: `moov` → `trak` → `mdia`/`mdhd`/`hdlr`/`stsd` (`avc1`/`avcC`, `mp4a`/`esds`),
  `mvex`/`trex`, `moof` → `traf` → `tfhd`/`tfdt`/`trun`) and writes with `AVAssetWriter` passthrough, because **AVFoundation on the build
  machine reads these fragmented files with every timestamp doubled** (19 s reads as 37.9) while `mvhd`/`mdhd`/`sidx` and Core Audio agree —
  a composition exported passthrough would carry the wrong length. NAL length must be 4. Video and audio are fed from
  `requestMediaDataWhenReady` — feeding one then the other deadlocks at ninety per cent. **The AAC magic cookie for Core Audio is the whole
  ES descriptor, not the two-byte AudioSpecificConfig**: given the short form the writer produced an `esds` nothing opens, no audio track at
  all, *and reported success*. Found only by asking the output what it held — hence the duration comparison in the report.
- **The playlist route is the fallback** (the HLS manifest the app is handed; `SCIYTPlayerStreams`, `SCIYTHLS`, `SCIYTTransport` for
  MPEG-TS via our own demux + `AVAssetWriter`, `SCIYTStreamAPI` asking four stale InnerTube clients). Filed by video id so the right capture
  is simply fetched (detecting a mismatch was solving the harder problem; in Shorts announced, overlay and captured ids routinely differ).
  An unknown owner means "cannot tell" and cannot-tell must not mean no. The audio rendition is a separate playlist when the manifest says
  so (`AUDIO=` group; a variant's `CODECS` describes the presentation, not its parts — 0.11.0 produced silent files); packed AAC with no TS
  sync byte is renamed by its bytes, not its name. `+N` parts go through `SCIYTParts`: each part its own file named by index, join in numeric
  order — **order is guaranteed by construction, not arrival** (a misordered video downloads, saves and is wrong only when watched).
- **Why not what YTKACE does beyond this:** it carries its own SABR implementation, a TV route (PS4 TVHTML5 + a yt-dlp EJS solver for `n`)
  and FFmpeg (LGPL). Only the visionOS direct route is adopted — it needs no solver, no media library, no account.
- **Photos:** YouTube's Info.plist lacks `NSPhotoLibraryAddUsageDescription` (§4.1); "do not save to Photos" is off by default
  (the Centre is the home) and its refusal is written on the download's own row. The Share action exists in the same swipe menu.
- Download buttons: YouTube's own **download button under a video** (`YTSlimVideoDetailsActionView -hasOfflineButton`, §4.2) and a Shorts
  save button. The in-player save button sits in the player's top row (1.31.0, anchored to the control that changes, leading/trailing); a
  **Save** entry is added to the action row `YTSlimVideoScrollableDetailsActionsView` as a renderer through `-createActionViewsFromSupportedRenderers:` (really declared on 21.30.5
  while `YTSlimVideoDetailsActionView` is never constructed there — YouTube composes the row from elements in some builds; `targetId` ours, §4.5); taps arrive at
  `-didTapButton:`, and a button becomes the download button at `-setOfflineStatus:offlineability:`, not at construction. **Hold-to-save is gone** (removed in 1.37.0: 1.26.0 had already moved downloading onto YouTube's button after hold-to-speed-up started downloading, and a switch that
  only re-enabled a gesture the project had retreated from was clutter — see §4.2).

- **YouTube's own player stopped on iOS 16 / 21.33.6 — a stuck system decoder, cured by restarting the phone (n=1).** On the stock app, no tweak, regular videos played a second or two and
  stopped ("Something went wrong"); Shorts and this tweak's downloads were fine. The display layer reported `-12913` ("decoder busy") on `vp09` samples. **Two diagnoses were wrong and each shipped:**
  a missing proof-of-origin token (three releases of probe), and "this phone cannot decode VP9" — an "H.264 only" filter (1.40.0–1.40.2) that made *automatic* mode worse, because the server
  chooses the format itself and the client's list does not restrict it, and a switch that turned itself on and outlived the fault. VideoToolbox answered *yes* for VP9 on that phone throughout.
  After a restart, automatic mode played 100% with the filter off. 1.40.3 removed the filter; what remains is the read-only probe, the device line in the report, "Watch here" when the app's
  error is shown, and one alert per launch on `-12913`: restart the phone. **Not known:** why it began, or whether it returns. The full evidence and the order it arrived in:
  [`docs/investigations/youtube-ios16-playback.md`](docs/investigations/youtube-ios16-playback.md). **The lesson:** a switch that rewrites what the app is offered, to cure a fault whose
  cause is a guess about the device, is a second fault; and a setting that turns itself on outlives the thing it answered.

**Read against 21.41.5 with `tools/objc-diff.py --check` (2026-10-14) — the tweak was tested on 21.30.5/21.32.4 and the owner runs 21.41.5:** `MLVideo` no longer declares `-isPlayableInPictureInPictureByUserSettings`
(it is on `YTBackgroundabilityPolicyImpl`, fixed in 1.41.1: the old hook had become a method added to a class nobody asks); `YTSegmentableInlinePlayerBarView` is not in the binary but the marker hooks cover three bar classes and `YTInlinePlayerBarView` answers on 21.41.5 (no change needed);
`YTAdsInnerTubeContextDecorator` is now `YTAdsInnerTubeContextDecoratorImpl` (hooked in 1.42.1); the bottom bar class `YTInlinePlayerBarContainerView` is **absent** from 21.41.5, so the end-time label has no home there and only the top row is used.
1.42.0 added a quality-label button and a PiP button in the player's top row beside the save button (ideas from PoomSmart's YouQuality and YouPiP, MIT; placement ours): one hook builds up to three buttons, the neighbour
search skips all of ours (a button that measured its own sibling would walk), and each further button sits one gap beyond the previous, mirrored in Arabic. Both are **off by default and not run on a device**.
**YTUHD (software VP9/AV1 decoders + ABR policy changes) is deferred**: `MLABRPolicyNew/Old` and the decoder-factory selectors it hooks are not in 21.41.5.

**The Download Centre** is a **tab**, built as a pivot renderer YouTube draws itself (real label, selected state, width) — never a circle
painted over the bar; its icon is painted on afterwards because the `iconType` enum is unreadable. **History** (`FEhistory` browse id the app
already resolves) and the Centre are rows in the tab-bar arranger (Settings › Interface › Tab bar: drag to reorder, drag across to switch a
tab off, hide the `+`); every decision is on `pivotIdentifier`, never position. The tab bar is changed on the first `didBecomeActive`, not
during launch (§4.3). **YouTube's selected tab is never written** (1.52.0): telling the controller our identifier was selected left the content on the tab being left, so every other tab showed it (the owner's report, long-standing). The page is laid over what YouTube shows, only the drawn bar (`pivotBarView`) is highlighted, and it is handed back before `%orig` on the next tap. The page reaches the bottom of the screen and gives the bar's overlap to the safe area, because the glass bar floats. Neither seen on a device yet. The library and player (`SCIYTLibrary`, mini bar, lock-screen remote, PiP, sleep timer, resume) live in `Center/`; `SCIYTHostPlayer.x` stops YouTube's own
player when ours starts (two videos at once: an audio session only arbitrates between *apps*, and both players are in one process — the other has to be told, by name); files are named by extension; simultaneous downloads is a setting; a finished save of the same kind is
reported as already saved rather than refetched.

**The Centre's own player (`SCIYTPlayer`, 1.43.0) — what a player-only study and a simulator harness found.** YTLite 6.0's saved-video player (`docs/investigations/ytlite.md`) was read from its metadata
only and nothing of it was copied: closed, stripped, no licence, and the owner's consent is not its author's. The behaviours were written here from scratch. **Resigning active is not leaving:** the layer was detached on `WillResignActive` and reattached only on `WillEnterForeground`,
so the notification shade, Control Center, a Face ID sheet or a call banner (none enters the background) left sound under a black picture — reproduced in the harness (black at 0:25, audio running) and fixed by reattaching on `DidBecomeActive` too. Other faults found by reading it:
lock-screen Play dropped the chosen speed (`-play` resets the rate), the "unreadable" title stuck after the file opened, the time labels froze during a scrub, Play at the end of the last item did nothing, and the lock-screen artwork was redrawn on every update.
Gestures (`SCIPrefPlayerGestures`, default on, decided *when a recogniser would begin* so the switch is live): hold 2×, sideways drag seeks (a full width is 90 s or the file), the outer quarters drag brightness and volume, the middle is left to swipe-down-to-close, pinch fill/fit, two-finger tap pauses; the arithmetic is in
`SCIYTPlayerMath.h` and host-tested. Seek follows the *physical* right like the double-tap zones, not the mirrored scrubber. An audio/caption picker appears only when the file carries alternatives (captions are drawn by the layer itself once selected: seen "Caption 9" on screen), and a repeat button cycles off / all / one.
**Measured in the simulator only:** a hold of 5.3 s moved a 90 s test clip 10 s in 5.8 s of wall time (about 1.7× average; without the hold 5.8). The system volume slider does not exist in the simulator, so volume is unseen working. **Not built:** shuffle, a reorderable queue panel, the unplayable-file path, inverted fullscreen.
Nothing here has run on a device.

**One player at a time (1.44.0, `SCIYTArbiter`, read from 21.41.5's own binary — `tools/objc-classes.py --dump`, 33,809 classes).** Two players share a process and the audio session only separates *apps*; worse, **a lock-screen button is delivered to every handler on the shared
`MPRemoteCommandCenter`**, so Play started both. The old `SCIYTHostPlayer.pauseHost` worked in one direction only and knew only the watch-page controller. The rule (`SCIYTArbiterCore.h`, host-tested): one *owner*, the last to start audibly; YouTube's start within 1.5 s of one of our commands is the echo of the same
button and is vetoed, any other is real and pauses ours. Enforced at: `YTSingleVideoController -play` (every YouTube player; `-isMuted`/`-volume` tell a muted feed preview from a video), `YTRemoteCommandHandler` and `YTReelRemoteCommandHandler` (answer `NoActionableNowPlayingItem` while we own), the seven writers of
`YTNowPlayingInfoCenterPlaybackObserverImpl` (the entry is written by the owner only; a paused mini bar had been overwriting YouTube's, and `+stop` had been clearing it and deactivating YouTube's session), and `MLAudioSession` release paths (take the session back if ours is the one playing). Each hook is installed at runtime behind the class **and the exact encoding**, counted, and listed on the
diagnostics page; the 26 signatures were compared mechanically with the 21.41.5 dump. **Verified in the simulator** on stand-in classes with those signatures (the real hooks install on them; muted preview ignored, echo vetoed, YouTube's handler refused while we own and answering while it owns, takeover both ways) and background audio ran 10 s on the home screen; **not run inside YouTube or on a device.**

**Languages and captions in the saved file (1.45.0, from the direct route's own `/player` response).** A dubbed video serves one AAC per `audioTrack.id` (`en-US.4`, `ar.3`, `de.3`…, measured on `0e3GPea1Tyg`) and `captions.playerCaptionsTracklistRenderer.captionTracks` carries a `baseUrl` that answers `&fmt=vtt` with a plain 200 and no token (measured). The choice sheet now *selects*
and a bottom button downloads (the old sheet started on the first tap, leaving no room to choose); languages and captions open searchable lists because a video can offer 65 of them. `SCIYTFragments` writes extra AAC tracks and `tx3g` caption tracks into the one `.mp4` and then sets `alternate_group` in each `tkhd` **in the finished file** — AVAssetWriter has no setting for it (`addInputGroup:` hung) and
without it AVFoundation offers no audio or caption group at all (the host test fails with the call removed). Caption samples carry the silences between cues, because an MP4 text sample lasts until the next begins. **YouTube's automatic captions are "rolling"**: each cue repeats the previous line and a block opens with a line holding one *space*, which is content and not a blank line (trimming it lost every new line — found by the test).
AVFoundation adds a "Forced" twin to every caption track; the player's picker hides them. Fragmented sources for the test are made with AVAssetWriter's HLS segment profile (`movieFragmentInterval` did not produce `moof`). Run once on real files (25 min, 3 languages, 2 caption tracks): 146 MB, 2.4 s. **Not run from inside YouTube, nor saved to Photos, nor on a device.** AV1→HEVC conversion ignores the extras (said in the report).

**The lock-screen card did not appear at all (1.45.1) — a missing `playbackState`, found by asking the system rather than the tweak.** `SCIYTPlayer` wrote `nowPlayingInfo` and never set `MPNowPlayingInfoCenter.playbackState`. In the simulator harness MediaRemote (private `MRMediaRemoteGetNowPlayingClient` / `…ApplicationIsPlaying`, called from the harness only) named our app as the now-playing client with the title and rate 1
and answered **is-playing = 0**; the lock screen showed no card. With `playbackState` set on every write (and `Stopped` at teardown, unless YouTube owns playback), is-playing = 1 and the card appears (screenshot). The audio session is supposed to supply that state and does not reliably in an app that also hosts YouTube's player. **A card can be fully populated and still invisible: check
what the system believes, not what the app wrote.** Not seen: the transport buttons and time labels (the simulator's card draws neither), YouTube's behaviour over our card, any device. `tools/sim-player/` is the harness (the REAL player sources in a throwaway app; media from `~/Desktop/Albrhi-PlayerMedia`; flags `-resigntest -hosttest -nptest -sheettest`) — it had lived in a temp folder that is emptied each day.

**Resumable downloads, playlists and audio tags (1.46.0).** Parts of a direct-route download are kept under `Application Support/AlbrhiPartial/<jobID>/NNNNNN.part` (sizes validated on resume, generation tokens in the task description so a late callback of a cancelled run cannot write, parts the system finished while the app was dead are adopted), and every job carries a **recipe** (`SCIYTRecipe`: video id, audio/video, the quality family, extra audio languages, captions) in `pending.json`. Resume **asks `/player` again for fresh URLs and re-picks the same choice from the recipe** -- URLs expire, so the old ones are never stored. Playlists are read with the **WEB client's `browse` (`VL<id>`, 100 ids a page, `continuationCommand.token`)**: the VISIONOS and IOS clients return 20 and no continuation (measured), so the route that serves downloads cannot serve this. The playlist sheet is a `UITableViewController` whose view *is* its table: a bar added to it scrolls away, so the Download button is the navigation controller's **toolbar** (a first version pinned a view with constraints and drew over the rows -- found by looking, §4.5). Audio saved as `.m4a` carries title, artist, album (the channel's name; YouTube gives no album) and cover; an `.mp4` keeps the title only (AVFoundation's common identifiers do not map the rest onto MPEG-4). **Not seen:** the system delivering parts while the app is dead (the simulator has no `nsurlsessiond`; the harness uses a foreground session, `useForegroundSessionForHarness`), a kill during the final merge (restarts from zero), the playlist route's HLS fallback resuming (it restarts). `tools/sim-player/build.sh` with `FULL=1` builds the real library into the harness (`-partstest`, `-dltest <id> [-audio YES]`, `-dlwatch`, `-playlisttest`, media served by `range-server.py`).

**The Centre player's second round (1.47.0): saved-file SponsorBlock, shuffle and queue, captions the player draws.** *SponsorBlock*: segments of **every** category are fetched once (`SCIYTLibrary -ensureSponsorSegmentsFor:`, after a download and at first play of an older file; the same hashed-prefix endpoint, nothing sent when the master switch or every category is off) and stored on the job; `SCISkipIndex` (host-tested) decides at play time against the categories that are on *then*, so a category switched on later reaches old files. An empty answer is asked again after a week because a failed request and "nothing there" look the same from here. *Captions*: the player reads the `tx3g` samples back (`SCIYTCaptionReader`, `AVAssetReader`, host-tested against a real muxed file) and draws them in its own label, over the picture's own bottom edge (`AVPlayerLayer.videoRect`, not the stage, which in portrait is a tall black field), so size (global) and timing (per job) are ours; the system's own legible track is deselected (an Accessibility "closed captions" setting selects it by itself and the line would be drawn twice). Not in picture-in-picture. Language tags come back as ISO 639-2 (`eng`) from `languageCode` when `extendedLanguageTag` is absent, and that string is what `audioChoice`/`captionChoice` remember. Shuffle is `SCIShuffleOrder` (current first, each once, seeded for tests) with a position that follows `next`/`previous` and is re-found by `-syncShuffleToIndex` after any other change of `index`. **Sim-verified, not device-verified**: the skip on a 90 s clip (a sponsor at 20-30 s skipped, an intro whose category is off left alone), the shuffle visiting four rows once each, the queue sheet and the jump, the caption label and settings sheet, the `.srt` text. Not seen: dragging rows by hand, the share sheet of an `.srt`, real SponsorBlock data during playback. Harness flags added: `-sbtest`, `-captest`, `-caplang <tag>`, `-capdelay <s>`, `-capsheet`, `-queuesheet`, `-shuffletest`.

**The download engine's second round (1.48.0), from reading OmniGet (§3.6 pointer) and measuring.** *Clients:* `SCIYTClients` is a table (visionOS, iOS **20.10.4**, Android VR 1.60.19) and `askForVideo:clientIndex:` walks it. **Measured 2026-11-05 on six videos from this machine:** visionOS gives direct URLs for all six *with* a `/guide` visitor id and `LOGIN_REQUIRED` for five without; iOS 20.10.4 and Android VR give them with none; **iOS at the current app version (21.41.5) gives no URLs at all**, so the old version number is deliberate; every one of those URLs answered a `&range=` request with 200 and the right bytes under a generic User-Agent. A held-back answer (tallest picture ≤360p for ≥2 minutes) is kept and the next client asked; a refusal that is the same for everyone (private, removed, region) stops. *Parts:* a download task "finishes" with a 403/429 **body saved as an ordinary file** -- before 1.48.0 that was accepted as a part and surfaced minutes later as a size mismatch; the status and the declared size are now checked per part, 429/503 retry after 3 s, 6 s… and tell `SCIYTConcurrency`, 403/410 fail by name. *Parallelism* is **learned across runs, not inside one** (the background session fixes its connection count at creation, and queueing every part up front is what keeps a download going with the app closed): a run of ≥24 MB and ≥4 s records bytes/s at the count it used, the next session starts at the better count (+1 while it pays by 8%, −1 when it does not, halve on a refusal and stay under it for four quiet runs); the person's fixed 4/6/8 still wins. Simulated only. *Pre-flight:* `SCIYTPreflight` estimates a batch from the lengths the playlist page itself states (`playlistVideoRenderer.lengthSeconds`) and the **upper** part of the measured MB/s per height (1080p 0.38-0.53, 720p 0.12-0.30, and two lecture videos came out at 0.34 -- an estimate is a range, and a verdict that errs low fills the phone); too big disables the button. *Failures:* `SCIYTFailure` turns playability text, NSError and HTTP status into one named cause with its action in the sentence. *Sniff:* `shared/src/SCIMediaSniff` refuses HTML/JSON/XML and empty files only (never demands a recognised container) and is used by the Download Centre, X and Instagram (TikTok already checked tracks). *Albums:* `album`, `albumArtist` and the `trkn` atom (verified read back from a written .m4a) with the playlist's title and each video's position in the **whole** list; the Centre's "Album" swipe copies the tracks as `01 Title.m4a`… and opens the share sheet. **iOS gives no public way to put files into the Music app's library**, so AirDrop-to-Mac / Save to Files is what is possible; a jailbroken write into the media database was not attempted (fragile, and out of the sandbox). Harness flags added: `-badfirst` (breaks the first client to prove the cascade), `-height`.

**Saved sound missing from the lock screen (1.49.0, open): the simulator cannot reproduce it.** `-nptest -start 2` (a saved sound) asks MediaRemote the same questions as for a video and gets the same answers (client = the app, title, rate 1, *is playing = 1*), so the cause is device-only. Differences between the kinds in the code: no picture layer for a sound, and nothing in the player ever told iOS it receives remote-control events (YouTube's own player does). 1.49.0 calls `beginReceivingRemoteControlEvents` once, re-publishes the entry 1.2 s and 4 s after a track starts (the first write happens in the same call that pauses YouTube's player, which can wind down over it) and records two `later` diagnostics lines (title, state, owner, audio-session mode, other audio, `timeControlStatus`). **A hardening for an unverified hypothesis, not a cure**; the report from the phone decides. Chapters and the highlight come from `SCIYTSponsorClient annotatedSegmentsForSavedVideo:` (`actionType=skip|poi|chapter` must be asked for by name -- the server answers skips only otherwise; `poi_highlight` was seen live, a `chapter` answer never was). Bilingual captions are `+[SCIYTSubtitles bilingualPrimary:secondary:]` drawn by the same label. **Return YouTube Dislike (1.49.1)** is a top-row button built like the quality label (`SCIYTRyd`; the id comes from the `didActivateVideo:` hook SponsorBlock already uses; off by default, the row says a third party sees the video id; `/votes` answers `likes`, `dislikes` (an estimate), `rating`, `viewCount` -- measured live); **not placed under the video beside the like button, whose element-based UI was not measured.** Not built: on-device transcription (YouTube's `Info.plist` has no `NSSpeechRecognitionUsageDescription`, and asking without it ends the process).

**Next started the next track at the last one\'s minute (1.49.2).** `-next`/`-previous` move `index` and *then* call `-load`, whose "remember where the track being left stopped" asked `[self current]` -- already the new track -- so the old playhead was written onto it and its resume-position logic then jumped there; the track after inherited the next one\'s. State that has to describe the *outgoing* thing must not be read through a pointer that has already moved: `loadedJob` is the job the AVPlayer really holds. Measured in the harness (`-nextcheck`): the second track began at 2.3 s after Next at 13 s. **That fix alone did not cure the phone (the owner's report, same day):** the wrong position was already *stored on every file* by the releases before it, and resume read it back. A fix to a cause is not a fix to the data it already corrupted, and the harness had clean files; 1.49.3 resumes only when a row is picked from the list (`openedFromList`), never for a sound under ten minutes, and zeroes any stored position of a track that starts from the top. The harness now plants a stale 95 s on every track first.

**The app stopped launching in 1.29–1.31 and the lessons are in §4.3** (three hooks asking for layout from inside layout; `-topControls`
doing work per call; icon repaints; dead code woken by the `SCISafeValueForKey` fix; `_ASDisplayView`). The launch guard and `NOHOOKS`
exist because of it. One failure was cured by clearing the app's data, and on a second phone by deleting the app (1.31.1 added two guards on the tab bar for it).

**Ads** are blocked in three places — the app stops asking (request level), promoted rows are dropped (feed filter through *all three* doors,
measured against the server marker `ad_slot_logging_data`/`SLOT_TYPE_IN_FEED`), and the player refuses pre-, mid- and built-in ads — plus the
runtime-installed gates from YTKACE (1.32.0: player response, Shorts list, subscription pop-ups; each records installed / class absent /
method absent / encoding found, then counts hits; ships on 21.33.6 and 21.39.4, so most are absent on 21.30.5 and say so). **Declined on
purpose:** its queue "without Premium" and Premium logo. **Playback-error recovery** (1.33.0, YTPlaybackFix approach, MIT):
`handleError:` for error 14 and 0 → wait 0.8 s to see playback really stopped → reload the player and seek to the same second, **budget three
reloads per video per two minutes counted in reloads, not errors, handing the app's own error back when it gives up**, every error tallied by
domain and code. It was declined first on "nobody reported it" and taken the same day when the owner said the screen appears often: **a symptom
people put up with never reaches a bug list.**

**SponsorBlock**: eight categories each with a switch, coloured markers on the bar (iSponsorBlock, GPLv3; **one marker set per bar** — a global
once served every bar until 1.22.0), private hash lookup. **Quality ceiling** per Wi-Fi/mobile, full quality list. **Settings (six pages: Downloads, Player incl. quality, Screen, Ads and clutter, SponsorBlock, General; redrawn in 1.52.0 to match Instagram's: system colours so light and dark both read, a header card with health and language, coloured tiles, a choice is a pushed list with a mark, never an action sheet)** open with two
fingers anywhere (a settings entry in YouTube's own screen crashed the app twice: it must satisfy tables the tweak cannot reach); the report is
on request (§4.4). YouTube is hooked on its model and service layer, never its views, except the marker colouring (laid out with frames; a fault
there costs colours, never the video).

### 5.3 X (`tweaks/twitter`)

- Classes: see §4.1. **One capture point serves downloads**: `TFSTwitterMediaInfo`, the model every surface builds (timeline, full screen,
  quoted posts, DMs). The in-video button goes on `ImmersiveActionsStackView` (members `ImmersiveActionButton`; the old
  `ImmersiveInlinePlaybackButtonsStackView` is gone from 12.15 — both names are hooked, the report says which attached), the status bar is
  `TTAStatusInlineActionsView` (`-setViewModel:options:displayType:displayTextOptions:account:` is the bind point; X adds its own buttons to it so
  it takes another). The button is draggable and pinnable (0.19.0, confirmed on a device).
- **Feature switches**: the tweak records every question X asks and lets the user answer any of them (341 keys over 345,902 questions on 12.14);
  what a key *means* is read from its name and the screen says so; **`app_attest_*` is never offered** (§2). Fifteen features arrived in 0.17.0
  (BHTwitter, architecture only): link cleaning (`s`/`t` stripped), `t.co` shown as its target, Safari, search history withheld, Face ID cover
  (cover up *before* the prompt; a device that can evaluate neither biometry nor passcode is let through), who-to-follow/topics/trend videos
  refused at `TFNItemsDataViewController -tableViewCellForItem:atIndexPath:` by the view model's class (cells shown as well as hidden — reuse),
  view count and bookmark hidden, post-as-image on long-press share, confirmations (never before an unlike/unfollow), undo-post toast, bio
  translation, HQ upload, single photo uncropped (attachment type 2), LTR text (marked cautious). Four of BHTwitter's have no target in 12.20 (`_t1_showPremiumUpsellIfNeeded`, `-isVODCaptionsEnabled`, `TFNTableView -setShowsVerticalScrollIndicator:`, the cache clear) and two classes were renamed
  (`TTMUploadConfiguration` for `TFNTwitterMediaUploadConfiguration`, `TTSSearchTypeaheadViewController` for `T1SearchTypeaheadViewController`). The view count is answered by
  `view_counts_public_visibility_enabled`; `audio_articles_enabled` was the same hide-versus-forbid shape as the voice-room keys.
- **Spaces/tabs:** `-_t1_initializeFleets` on `THFHomeTimelineItemsViewController` (`v16@0:8`, main executable) is withheld to hide the strip;
  the bottom bar's `…AppNavigationTabEntry` objects declare `-isExcludedFromTabBar` and `-isTabViewSideBarOnly` (`B16@0:8`), forced together
  (the second is the iPad half). Communities and Profile in the bar are confirmed on a device (0.16.0); Spaces removal is at `-setTabViews:`.
- The settings are a **registry** of sections registered in `+load` from their own files (§4.5), reached by a two-finger hold on X's own window.
- **NeoFreeBird (0.21.0)** is the first reference for X that is **both current (written against 12.31) and carriable (GPLv3)**; our own IPA is 12.20, so every class,
  selector and key it names was checked against 12.20's metadata first (`tools/objc-classes.py` over `Twitter`, `T1Twitter`, `XAppLibraries`, `TwitterSPMMigration`;
  keys by searching the binaries for `key\0`). What differed from ours and was fixed: the switch layer answered only `-boolForKey:` (typed getters and the
  `TFSInstrumentedFeatureSwitches` wrapper are hooked now, each group only when the class answers *every* selector with the 12.20 encoding), and the timeline filter hid
  cells (a gap, and not reached on the collection-view path 12.28 introduced) where NeoFreeBird filters the **section data** in `TFNItemsDataViewController`
  (`setSections:restoreScrollPosition:` and `updateSections:reconfigureItemIdentifiers:withRowAnimation:completion:` are the two doors it hooks; ours also covers five more).
  Spaces gained a third path, `T1FleetLineHeaderController -_t1_shouldShowFleetLine`. **Not taken, on purpose:** the premium unlock (`TFNTwitterAccount -isSubscribedTo:` →
  YES for tiers 0/7/8 and `subscriptions_gating_bypass` — §2 Money), the age-verification bypass (the owner's call, not a default), web login/reply/posting and the account-location
  lookup (they harvest `auth_token`/`ct0` and send GraphQL the app never sent), and Tenor GIFs (a shared API key and a third party reading searches). **DM video/voice download**
  needs `DMConversation`/`ChatConversation` classes that are not in 12.20, so it cannot be checked here and is not written. What was taken needs a device: the typing frame shape is
  NeoFreeBird's measurement on a newer X (the report counts frames seen and dropped), and nothing in 0.21.0 has run on a phone.

### 5.4 TikTok (`tweaks/tiktok`)

- **Two reference tweaks doing one job use different selector names, and reading only one keeps a feature broken for eight releases.** NA9's symbols
  (`AWEFeedViewTemplateCell$na9AddDownloadButton`, `$downloadVideo`, `$downloadProgress`, `AWEAwemeACLItem$setWatermarkType`, `AWEAwemeModel$canDownload`/`isPreventDownload`)
  say it **asks the app to download its own video** and puts the button on the cell; of those `downloadVideo`, `downloadProgress` and `watermarkType` are in 46.4.0,
  `downloadHDVideo`, `canDownload`, `isPreventDownload` and `AWEFeedViewTemplateNewCell` are not. VibeTok has a whole `MSGDownloadSettingsViewController` and sends
  `-h264DownloadURL`/`-playURLList`/`-urlList`/`-originUrl` where NA9 sends `-playURL`/`-bestURLtoDownload`/`-originURL`; `-originURLList` is the only one both send.
  Class names that do **not** exist as exact strings in 46.4.0: `AWEPlayVideoPlayerController`, `TIKTOKProfileHeaderView` (plausible replacements
  `AWEPlayVideoPlayerControllerClass` and a `TTK` family were not confirmed enough to hook).
- **Architecture, every class confirmed against a real 46.4.0 IPA** (`MusicallyCore.framework`; the executable is a stub). The ad filter
  refuses an `AWEAwemeModel` marked `-isAds` (also `isAd`/`isAdItem`/`isAdsOrPseudoAds`) as it is built, never as a view hidden after, and the
  launch splash ad; the jailbreak answers cover confirmed checks and are always on (the switch went in 0.29.0) (`AWEAPMManager +signInfo` → `"AppStore"` is a jailbreak answer, not an ad
  control — misfiled once by name); privacy is **three** independent switches (a story's seen mark, a message's read-sync — its local-only
  sibling is left alone, the same local/receipt line as Instagram — and a profile view via `TTKProfileViewsVisitor` `-visit:` / `-p_shouldReportHasVeiwedProfileForUser:`); more logged-in accounts;
  messages taken back stay visible *and marked*; a record of profile visitors; the seek bar kept visible by refusing the hide
  (`AWEFeedPlayerBottomProgressBar` `-setHidden:` → NO, `-setAlpha:` refusing zero — the app often has the view and chooses not to show it);
  the publish date from `createTime` in a frame this code owns. **"Save media from a comment" was listed here as existing for eight releases after it had been deleted** (0.20.0 removed it on request; this file and the README kept
  describing it), **and the class it named is not the menu**: `TTKCommentAppReviewsLongPressHelper`'s `-buildActionSheetForModel:index:`, `-addCopyActionToSheet:content:` and `-copyCommentContent:` fired **zero times** on 47.1.0 while a comment was long-pressed and copied; the video
  comment panel's menu is built from `TTKCommentListRowAction…Handler` objects (0.28.0, below). A feature description is a claim about the code; delete it with the code.
- **The button belongs on `AWEFeedViewTemplateCell`** (its `-configWithModel:`/`-configureWithModel:` fire on every reuse and hand over the model; the rails
  `TTKFeedInteractionStackView`/`TTKFeedRightInteractionStackView` rebuild their arranged subviews, so a guest is swept out — both rail hooks remain and stand down
  whenever a cell button exists), at index 0,
  its frame owned by this code; the model is on **`AWEFeedCellViewController.model`**, reached through the cell's `-viewController` (the cell has
  no aweme accessor — NA9 hooks `AWEAwemeBaseViewController` while putting its button on the cell; those are two halves of one design). The
  item is **re-resolved at tap**, never read from what was stashed at construction. A photo post's index comes from the paging controller
  (`AWEPlayPhotoAlbumViewController -currentIndex`, `Q16@0:8`, via `activePhotoAlbumController`), not `AWEPhotoAlbumModel.currentIndex` (which
  has an `initialIndex` sibling — the shape of a value set once).
- **Where links come from:** `AWEVideoModel.downloadNoWatermarkURL.originURLList` (confirmed from the class's own accessor list); the class
  also has `downloadURL` (the watermarked save copy, reliably the largest file), `h264DownloadURL`, `bitrateModels`, `playURL`, `playLowBitURL`.
  `bitrateModels`, `SDRBitrateModels` and `HDRBitrateModels` are the **same five gears** on this build (gathered, deduplicated in the report); every gear ever seen is named
  `lower`/`lowest` and none carries a `selectedAudio`, so audio is muxed and simply follows the bitrate (the two-stream theory was disproved by the probe built to test
  it). `bitrateModels` is populated **progressively** (a read before the app fetched real gears sees placeholder numbers — two different lists and one
  list read too early look identical in one snapshot), and `__playBSModel` and siblings are one gear at the same low bitrate. `-bitrate` is read
  through a cast taken from the runtime encoding; the ladder is only walked for a *settled* model (`+captureSettledModel:` is a second entry
  point, not a flag — "is this safe to walk" is a fact about the caller); a failure falls through to the ordinary chains.
- **Ranking is kind first, bytes second** (every wrong-file report was a different property size cannot see): a clean copy beats a watermarked
  one, video beats audio (0.14.0's `HEAD` kept only `Content-Length`: a 0.9 MB `audio/mpeg` beat an `.mp4` whose server answered 400 and the save
  was the music), the demoted `h264DownloadURL` (a larger H.264 is the worse picture next to a smaller HEVC — `AWEVideoBSModel` declares `codec`
  and `isBytevc1`) goes last (`SCITTOriginIsDemoted`), and bytes settle ties only *within* a kind (photos too: the largest variant was
  `userWatermarkedPhotoURL`). Origin travels beside each URL in lockstep arrays (walked by index, never re-found by value). A link that refuses
  `HEAD` is measured with a one-byte range `GET` (`Content-Range` carries the total) and is **not** "worst". 1080p60 was confirmed through the
  external switch; **internal-only downloads are 720 at 30 fps** because that is what TikTok streams.
- **The external HD switch (off by default)** fetches via `tikwm.com`, which is an **API, not an endpoint** (one JSON request names the links; the
  `…/hdplay/<id>.mp4` shortcut works only afterwards — NA9 parses JSON for exactly this call; a missing `User-Agent` was not the cause, tested
  with `curl`). It returns the **original upload**, which on some videos is dramatically better (13.9 MB vs 4.5, 60 fps vs 30) and on others is
  byte-for-byte what the tweak already had (3,786,622) — **n=1 was generalised twice here, in both directions**. When on, it takes precedence over
  the ranking (a switch the user turned on is a decision, not an input), and an unavailable service costs nothing. Both reference tweaks carry
  the same `tikwm.com` format string, so the reliability people attribute to their buttons is the external service, not a better internal chain.
- **Photo posts** are an `AWEPhotoAlbumModel` under `-photoAlbum` (list `photos`, elements `AWEPhotoAlbumPhoto`: `originPhotoURL` as posted,
  `thumbnailPhotoURL` a preview) — a photo post carries a video model too, so the picture branch is asked **first**. Saved one at a time with
  "saved N of M", **it asks first** (this picture or all, defaulting to the visible one), and a single picture can be saved as a 10/30/60-second clip
  with the post's own sound. Photos infers a type from the file name of a *data* resource: bytes are named by their first four bytes (a WebP
  announced as JPEG earned `PHPhotosErrorDomain 3302`), `originalFilename` set, JPEG re-encode as a last resort via `ImageIO`; downloads use
  `NSURLSession` because `+dataWithContentsOfURL:` cannot report an HTTP status. A format string is a callee with types (`%.0f` with an `int`
  literal read every clip as `0 seconds`).
- **Settings** (redesigned in 0.24.3) are the system's own inset-grouped list (`UICollectionLayoutListConfiguration`, cell registrations, `UIListContentConfiguration`) under a header card: one row per registered section (outline icon, name, "on/total", chevron), and inside a section a title with its note beneath, the switch at the end (the whole row flips it), a choice showing its current value on the second line. Colour is meaning only (accent on a switch, orange on a warning); icons are the outline variant of the registry's symbol (`SCITTRowIcon.h`), shared with the status report. The registry (`SCITTRegisterSection`) is unchanged: the redesign touched drawing only. **Regrouped 2026-12-02:** the eleven section files are gone; `Settings/SCITTRowCatalog.m` defines every row once (looked up by its title key) and `Settings/SCITTSectionLayout.m` says which row sits in which of nine sections (Saving, Clean-up, Watching and limits, Profiles, Comments, Privacy & messages, Confirmations, General, Advanced); a section and its rows share one colour tile. The string tables are `Localization/SCILocalizeEN.m` and `SCILocalizeAR.m`, which `tools/check.py` reads as one text; the download banner is a capsule with an accent tile and bar. **0.34.0:** the root has a gradient header card (health, on-count, a language choice written to `albrhi_language`, which `SCILocalized` reads before the phone's) and a one-line note under each section; the same shape as YouTube 1.52.0 and Instagram 4.10.0, so a change to one is owed to the other two. A label under a language override is aligned explicitly (`SCITTAligned`): "natural" follows the app's direction and English on an Arabic account wrapped against the right edge. **Look at it before changing it:** a throwaway simulator app that compiles `SCITTStatus.m`, the registry, the sections and `SCILocalize.m` with three stubs (`SCITTReport`, `SCITTWelcome`, `SCIPanelAllowsThisApp`) builds in seconds with `clang -target arm64-apple-ios15.0-simulator` and was how this one was drawn, in light, dark and Arabic. A one-row-away copyable Status report names every number behind every feature; the way in is the Albrhi section in TikTok's own Settings (the two-finger hold is an off-by-default option). **The update screen** (`SCITTWelcome`) appears once on the first launch after an update that raises `kSCIWelcomeEdition` (an integer in SCITTWelcome.m, stored as `welcome_edition_seen`; a patch release leaves it alone and stays silent), says what changed in a light tone, and is recorded as seen when it is *drawn*, never before (the old screen used its single showing up when no window existed). It waits for an active app with a key window for about half a minute. Reduced-motion phones get no confetti and no staggered entrance. Raise the edition by hand when a release has something worth telling; the rows are `welcome_r1..r4` in both tables.
  Confirmations (like heart *and* double tap, follow on feed and profile) are off until turned on.
- **Region, speed and app lock (0.22.0), from TTF-Mod-iOS (a BHTikTok++ fork, unlicensed: architecture only).** Region is a **choice, real by default**: no key on disk means nothing is rewritten, only
  **getters** are answered (a setter hook would leave the lie in TikTok's own cache after the switch went off), and the row says it tells TikTok something untrue. The reference ships it on, set to Kazakhstan, without asking.
  Confirmed on 46.4.0 with `tools/objc-classes.py`: `TTKStoreRegionService`, `TIKTOKRegionManager` (seven class methods), `ATSRegionCacheManager`, `TTKStoreRegionModel`, `TTInstallIDManager`/`BDInstallGlobalConfig -currentAppRegion`;
  **`TTKPassportAppStoreRegionModel` is not in the binary** (the reference hooks it). The country table (36 entries, ITU E.212 codes) was written here and is best effort. Speed: `TTKMediaSpeedControlService`'s three rate
  calls map 1.0 to the chosen rate and leave every other rate alone (hold-to-speed-up keeps working); **which of the three moves the player is not read from the binary** and the report counts each. App lock: notifications +
  LocalAuthentication only, no TikTok class. Not taken from the reference: fake follower/verified numbers (deceiving others), its long jailbreak path list (`/bin/sh`, `/usr/lib/dyld` exist on every phone), unguarded hooks.
  New settings row kind `kSCIKindChoice` (first option = default = key removed). **Not run on a device.**
- **Profile background (0.25.0): TikTok ships the whole editor and the server keeps it off.** The binary has `TTKProfileBackgroundService`, a coordinator, crop, photo and video preview, an education manager and an
  edit request/result; `TIKTOKProfileEditMainViewController` has the buttons (`p_didTapProfileBackgroundChangeButton`, `p_runProfileBackgroundFlowWithBgInfo:sourceView:`, ivars `_hasProfileBackgroundComponent`,
  `_hasProfileBackground`, `_profileBackgroundInfo`). **Who reads the flags** (caller scan, `docs/investigations/na9-scripts/callers.py` over `MusicallyCore` 47.1.0): `+[TTKABTest profileBgInAllowList]` and
  `profileBgEnableConsumptionGroup` (`q16@0:8`) are read by `-[TTKProfileComponentDataController getRequestParamsWithParams:isCurrentUser:]` and by nothing else, so they are **request parameters**: the answer is the
  server's. `TTKProfileHeaderAdaptor p_setupComponentsWithModel:isCache:isPreload:` reads `hasProfileBackground`/`hasProfileBackgroundData`; `profileBgReduceTransparencyFixEnabled` has no caller. The editor shows its controls
  when `p_resolveProfileBackgroundSnapshot` finds `TTKProfileComponentResponseModel -profileBackground`. Ours (`Features/Profile/SCITTProfileBackground.x`, switch `profile_background`, **off by default** with the cost on the
  row) answers `profileBgInAllowList` with 1 and, only inside the editor's resolve and only on that thread, gives an empty `TTKProfileBaseComponentModel` (`bizData = @{}`) when the response has none. Each of the three hooks
  installs on its own behind the encoding check; `objc-diff --check` against 47.1.0 passes them. **Confirmed on the owner's phone (2026-10-27, 0.25.0): the editor appears and works** ("اشتغل و طلعت الميزه ممتاز"), so `bizData = @{}` is a shape it tolerates and the allow-list flag is enough for his account. **Still not known:** whether
  the server accepts the change for every account (one phone is one data point), (the reference passes the same thing: its imports include `___NSDictionary0__struct`, i.e. `@{}`; an earlier line here said it passed "something else", which was a guess from a constant that had not been resolved). `profileBgEnableConsumptionGroup` is left alone: it concerns *viewing* backgrounds.
  The idea came from `ProfileBanner` (unlicensed, §2); only the places to look were taken.
- **Browsing switches (0.26.0, all off, section «Browsing»): decisions, not views.** Who asks was measured first (caller scan, 47.1.0): `TTKPlayInteractionTikBotElement -p_shouldShowtikBotButton` is read by `-containerDidFullyDisplayWithReason:`,
  `AWEThirdWebModuleServiceImpl -shouldOpenURLInIAB:` by `-tryOpenURL:dataflowId:` of two classes (**`PHFDfidRouterServiceImpl` declares its own copy of the decision, which 0.26.0 never hooked: grep every implementer**), `AWEFeedContainerViewController -segmentControlInitialIndex` by `_generateSegmentControlByReason:` and `p_onFinishLogin`. The Following tab is found **by class**
  (`TikTokFeedTabItemFollowControl`), never by title (titles are translated); it is applied only until the feed first appears, behind a "did not finish" flag that stands the feature down until the switch has been seen off. **`TTKEditProfileBioStrategy -maxTextLength` is not the only
  reader**: `AWEProfileEditTextViewController` has its own `maxTextLength` for nickname and username too, and was left alone, so whether the bio really lengthens is a question for the counter. The copy menu (hold the download button) and the avatar Save button are this tweak's own views, not additions to TikTok's long-press
  panel (never read). **The hold on the button did nothing in 0.26.0**: a recogniser on the button loses to TikTok's own feed long-press, so 0.26.1 follows the touch from `-[UIWindow sendEvent:]` (the Instagram 4.7.9 lesson, §5.1) and also copies the name or bio under a hold on a profile; its report line keeps the class chain of the last hold that matched nothing. `+[BDADeviceHelper isJailBroken]` joined the bypass. **None of it has run on a device.**
- **Links in Safari did nothing in 0.26.0, and the reason was in the reference all along (0.26.2).** The first version hooked the "browser or system?" decision of one class. The reference (decompiled, not copied) intercepts where an address *enters*: `GBLRouterImpl`'s four `openURLString:…` and
  `AWE3rdWebContainerService`'s `openURL:…`, opens an http(s) address with `UIApplication` and **swallows the call**, with a `WKWebView loadRequest:` net underneath. Two further facts the first version missed: **TikTok wraps outbound links in its link-safety redirect** (a host containing `tiktoklinksafety`
  or a path beginning `/link/`, the real address percent-encoded in a query item), so "is this address foreign?" asked of the wrapper says no -- unwrap first; and the reference's list of TikTok-owned hosts is nine suffixes (`tiktokv.com`, `tiktokcdn.com`, `byteoversea.com`, `bytedance.com`, `musical.ly`,
  `ttwstatic.com`, `ibytedtos.com`, `tiktokglobalshop.com`, `capcut.com`), to which `tiktok.com` is added here. **Which door a bio or comment link takes is not known from this machine** (the router's callers are live-room components and `TPPieceParser handleClickableStringPiece:`), so every door counts
  (**one door is measured, though**: `AWE3rdWebContainerService -openURL:dataflowId:` is called three times by `TTKWebRouterUniversalThirdInterceptorV2 -handleBeforeAspect:error:`, the web router's "universal third-party" interceptor, and by `TTKAttributionLinkStickerDisplayHandler -p_openURLWithUniversalLinkOrIAB:linkName:` -- the path a third-party address takes)
  and a foreign address a web view loads with no door having caught it is named with its class chain on the Status screen. Not run on a device.
- **The download banner has a cancel button (0.26.4), and the banner still takes no touch except that button's.** `SCITTBannerView -hitTest:` answers for the button's circle plus 8 pt and returns nil elsewhere, so the feed keeps scrolling under it (measured in a simulator harness: a tap on the banner body reached the control beneath). Cancelling is
  an **epoch**: every operation (`+save:`, `+savePhotos:`, `+saveClipFromPicture:…`) notes it at the start and asks "is it still mine?" after every wait; `+cancelAll` bumps it, cancels every request registered in a weak table (`SCITTTrack`, the four shared-session requests) and invalidates the video sessions. Measured against a throttled local server: the
  connection was dropped on the tap. A late callback must never put the banner back (`-report:ok:since:`, the `cancelled` flag on `SCITTDownload`). What stays: pictures already saved, and the Photos import once the file has fully arrived. Not run on a device.
- **Cache cleaning (0.26.4, section «Storage») -- what NA9 does, read with REA 2026-10-29, and what this tweak does differently.** NA9's `na9_autoclear_cache` is read in a **constructor** (`__init_offsets` entry `0x7d7a0`, so it runs when the dylib loads, before TikTok's own
  code) and dispatches `+[TTKHelperTools clearCache:NO]` to a **global background queue**, concurrent with TikTok starting. `+cachePaths` = `Library/Caches`, `Library/Application Support/gurd_cache`, `tmp`; `clearCache:` lists each and `removeItemAtPath:`s every entry; the flag decides whether `gurd_cache` is skipped
  (launch: skipped; button: not). Its control flow is flattened (`br x9` to the next instruction, targets computed from a table, a word and an XOR key), so the decompiler stops after the first line: the targets were computed by hand from the table and the key. Ours renames entries into one trash folder and empties it afterwards, skips what was written
  after launch, offers a size threshold instead of "every launch" (a wipe also deletes what was just preloaded for the first swipes), and **never touches `gurd_cache`** (what it holds is not known; its size is in the report). **A cache clean cures a full disk and a corrupted cache, not lag and not hook crashes; do not promise more.** Measured in a simulator with fake folders only.
- **Driven end to end in the simulator (0.26.5) -- six faults a report would have taken rounds to find, each seen on screen.** (1) **The copy menu opened with TikTok's own long-press panel
  (Report / Download / Clear display) under it**: the window follower never consumes a touch, so TikTok's recogniser recognised at the same half second; at touch-down on one of our buttons the other
  one-finger long-press recognisers above it are switched off and given back at the lift (`SCITTSilenceForeignHolds`; the two-finger settings hold is exempt; the report counts the touches). (2) **The copied
  share address carried the sharer's tracking** (`_r`, `u_code`, `_d`, `sharer_language`, `share_item_id`, `source`): on a tiktok.com host everything after the `?` is removed from the video and sound links.
  (3) **"Start on Following" opened Community after a fresh install**: a cold start asks `segmentControlInitialIndex` with Following as the *first* item and inserts Community in front afterwards, so the live
  row said 0; the index remembered from the feed's first appearance (the complete row) is preferred and the report shows both. (4) **The settings sheet had no bar, no title and no "Done" after a profile
  had been visited**: TikTok's pages hide the navigation bar and the hiding outlived them; our pages show it in `-viewWillAppear:`. (5) A cache size read "132.5 MB · 261 KB" (two numbers read as one); it is
  one number. (6) The auto-advance switch scrolled the feed away under an open copy menu, leaving rows that described a video that had gone. Measured and unchanged: the launch-time clean took Caches 150 MB to
  5 MB, tmp to zero, `gurd_cache` untouched; a save wrote a valid 13 s 720x1280 video with sound to Photos. **Not seen:** the cancel button mid-transfer (a local download ends in under a second), the avatar
  Save button and bio copy (a guest's profile header arrives empty). **A feature added to a settings row can break the row**: the new "current choice" value squeezed the title of the Region row to "Re-gio-n"
  until it was limited to short values.
- **Where NA9 puts its button, seen by running it (2026-10-29, authorised, simulator only, then removed):** an arranged 80 x 66 item of the right-hand column between bookmark and share, a glyph and a caption with no disc; settings in its own full-screen page, which TikTok's menu button opens. Done by giving the dylib stand-ins for `libsubstrate` and `libroothide` (`MSHookMessageEx` is five lines of `method_setImplementation`; `jbroot()` returns its argument), two copies of the stand-in because dyld refuses the same library linked twice, and `install_name_tool -change`. NA9 refuses a debugger (lldb: "lost connection"), so its view tree could not be dumped and its item was measured from screenshots. Our button now has the same shape (0.26.8): TikTok centres its icons at x = 49.67 of the 80-point item, not at 40, which is what the old nudge was imitating.
- Non-obvious refusals: `PIPOStoreKitHelper -isJailBroken` is not hooked (§2); the `tikwm` path was refused *as the fix, arriving quietly* and shipped as a
  switch once the owner asked knowing the trade — the earlier refusal was a different question, not wrong.
- **Reviewed against 46.4.0 and 47.1.0 (0.24.0): a hook that "attached" is not a hook that works.** Four findings, all from reading the binary rather than a report. (1) **Class method versus instance method, and a class that
  hides its methods.** `TTKStoryMarkReadService` is a Swift class: the runtime lists `-init`, `-initWithContext:`, `-readItemIDs` and `-setReadItemIDs:` and nothing else, so `-markAsRead:` was an added method nobody sent, in both
  builds; the report goes out through `+[TTKStoryNetworkService reportStoryViewedWithStoryID:uid:completion:]` (and the `unlocked:` sibling). `AppsFlyerUtils` and `IESLiveDeviceInfo` answer `+isJailbroken…`/`+isJailBroken` and were hooked as
  instance methods; `FBSDKAppEventsUtility -isDebugBuild` is an instance method hooked as a class one. `tools/objc-diff.py --check` finds exactly these (its group 1) and also lists the system-class hooks in group 2 that need a runtime
  question instead: **`%hook NSObject -jailbroken` made every object in the process answer YES to `respondsToSelector:`**, so it, and `-[UIDevice btd_isJailBroken]`, were installed only where `class_getInstanceMethod` finds the
  selector (**`-jailbroken` on `NSObject` and `+[IOSSecuritySuite amIJailbroken]` are back since 0.29.0, unconditionally, at the owner's request** -- see the 0.29.0 bullet below: neither exists in `MusicallyCore` 47.1.0, so they answer nobody there, and the cost named here is real). (2) **A flag nobody reads, and a feature that was removed.** `-[ABTestCodeGen addFollowsYouLabelEnabled]` is a thunk that forwards to `+[TTKABTest addFollowsYouLabelEnabled]`, and a scan of every selector load in `MusicallyCore` found no caller of either: the
  "Follows you" label belongs to the suggested-account card (`UserSuggestionCardContentView.followsYouLabel`, Swift) and 47.1.0 does not ask the flag. A banner built on `followerStatus` replaced it in 0.24.0 and **the owner asked for it to be removed in 0.24.2** (he suspected it of the crashes, and its banner was the download banner), so there is no "Follows you" feature and the key is unread.
  **Before hooking a getter, ask who calls it** (the scan: selref slot of the selector, every `adrp`+`ldr` of that slot in `__text`, nearest preceding ObjC IMP as owner; `__objc_stubs` are checked first. The scripts are in `docs/investigations/na9-scripts/`; the owner attribution is a hint, since Swift code sits between ObjC methods). Callers exist for the five suggested-account gates, `isForbidComment` (read by `-disableComment`), the sort gates, the
  LIVE-entrance gates, `p_markReadSyncToServerWithMessage:`, and `+reportStoryViewedWithStoryID:uid:unlocked:completion:` (from `-[TTKStoryManager _reportStoryRead:authorID:unlocked:retryCnt:]`; its 3-argument sibling has none and forwards to it). **Not verified: any caller of `AWETopLiveBubbleManager -canShow`** (the scan returns twenty-three sends of the shared selector, none attributable to that class).
  **An information banner must not look like a finished download:** `SCITTToast finishWithText:` is a green check and a full bar, so the video-count banner (and the read alert) read as "saved"; `noticeWithText:symbol:` has no bar.
  (3) **"LIVE" is four surfaces:** the item in the feed list (dropped at construction), the badge in the top bar (`AWEFeedContainerViewController` `_shouldShowMTLiveEntranceView` + `…OnLeft`/`…OnRight` +
  `-shouldShowLiveBadge`), the "someone you follow is live" bubble (`AWETopLiveBubbleManager -canShow`) and the strip in the Following feed (`GBLInfeedSkylightLiveCellController`, **not** handled -- no gate was found that is safe to refuse).
  (4) **The splash-ad hooks were dead:** `-isSplashDisabled` / `-shouldShowSplash` exist on none of the three managers. The real deciders (`BDASplashManager -pickModelWithBlock:isWarmStart:`, `-displaySplashOnWindow:`,
  `AWESplashManager -tryToShowSplash`) are on the launch path and are left alone until a device says what refusing them does. Settings: the preferred row is a **native section**, the recipe read by disassembling NA9 (`docs/investigations/na9-analysis.md`): hook `-[TTKSettingsViewController sectionViewModels]` (inherited from `AWEBaseListViewController`), append an `AWESettingsNormalSectionViewModel` built with `initWithModelsArray:` around a `TTKSettingsBaseCellPlugin` whose `itemModel` is an `AWESettingItemModel` (`setCellType:4`, `setType:1`), and catch the tap in `-collectionView:didSelectItemAtIndexPath:` by the item's identifier; all fifteen messages exist with the same encodings in both builds and are re-checked at install. The earlier inset row (a view in the collection view, `contentInset.top` making room) is kept only as the fallback when a prerequisite is missing. **Neither has run on a device.**
  **A closed reference's hook table can be recovered even when its strings are XOR-encoded and its calls go through trampolines:** emulate the decoding blocks linearly and read `MSHookMessageEx`'s argument registers (`docs/investigations/na9-scripts/`); and NA9's own hooks are dead on the same selectors ours were (`TTKStoryMarkReadService -markAsRead:` and others), so a reference tweak naming a selector is a lead, never evidence.

- **TikTok freeze with the picture and sound still going (0.31.4, 2026-11-25): a data race in the model-construction hooks, found by reading; the watchdog built first was removed.** The owner's report: no crash, no button answers, backgrounding does not cure it (so the main thread is stuck, not covered by a view: a stuck main thread cannot process the background transition, while the media threads carry on). A first answer (0.31.2/0.31.3) was a watchdog that sampled the main thread's stack and kept a ring of touch targets and a file; it was **removed at the owner's request**: a tracker that watches everything costs every launch for a fault few have, and its first phone report read `pings 0` (it waited for a `DidBecomeActive` posted before it started) and showed nothing. The cause found by reading instead: `AWEAwemeModel` and `AWEVideoModel` hooks ran `SCITTMedia captureModel:/captureVideoModel:` -- about fifteen getter chains per model -- **inside the model's own construction, on the thread TikTok builds it on (the feed parses on background queues; the phone's report counted 2,424 attempts in a short launch)**, writing `sciRecent`, the pending id/date/stats, the retry tables and several strong statics with no lock while the main thread read the same (the download button, the date, the report). `-init` also captured an empty model every time (failed, and queued it for ten retries on a 2-second timer). Concurrent `NSMutableArray` mutation does not crash reliably, it can spin. Now the finished model is handed to the main thread and walked there; `-init` no longer captures; `sciRecent` is behind a lock held only around our own touches, never around a call into TikTok. Also removed: the 0.31.0 `NSUserDefaultsDidChangeNotification` observer (a main-queue block on every defaults write, with a lock on `[NSNull null]`). **A rule for hooks on a model's `init`: do not call into the app's own getters from the constructing thread, and do not touch shared state there.** Not run on a device; the freeze itself has not been seen, so this is an inference from the symptom and the code, not a measurement. **0.31.4 did not cure it (the owner, 2026-12-02), and it was itself a cost: moving the walk to the main thread put dozens of walks a second, on the drawing thread, for videos mostly never shown. 0.32.0 changes the shape instead of the thread: nothing is walked when a model is built (the `AWEVideoModel` hook and `SCITTCapture.x` are gone, and so is the empty `-init` hook), and a video is resolved when it is shown -- `+[SCITTMedia settledItemForModel:]`: once at once, again after 0.4 s while it has produced nothing, up to two more times 2 s apart while its gears arrive, never one per layout pass; a tap always resolves afresh.** The rail used to re-walk the whole model at *every* layout pass (TikTok lays the rail out whenever it shows, hides or moves one of its items, constantly during a swipe) and return `recent.firstObject`, the newest capture of anything; it now asks for the video's own item, remembers which item holds the music disc (checked by identity, searched only when the rail was rebuilt) and, while a video has no item yet, lays the rail out again after 0.5 s, six times at most. **Reproduction attempted and not achieved:** 47.8.0 in the simulator with the date, no-repeat and copy menu on, 14 swipes, main thread idle at every sample (`sample <pid>`); the simulator's software H.264 decoder crashes the app within minutes with or without the tweak, so it cannot show a freeze. **Still not seen on a device: whether this removed the freeze.** **A rule for the next freeze: ask first which of our hooks runs per frame/per layout/per model, and what each costs the second time; the cause may be one of them doing too much, with no lock or race anywhere.** **0.32.1 (2026-12-02) found a real, older fault by looking at the screen instead of the code: after two swipes the third video wore the first one's date.** TikTok reuses a rail for the next video **without laying it out**, so `-layoutSubviews` (where the button, its item and the date were bound) never ran for it; logged in the simulator (ids and `createTime` per rail): the rail asked about the first video's model again and again while another video was on screen. The page that comes on screen is the signal that does fire: `AWEFeedCellViewController -viewDidAppear:` (once per video; the daily-limit counter relies on it), so a second hook there asks the rail to place itself again, at once and after 0.6 s (TikTok fills the account row after the page appears). `-[AWEAwemeBaseViewController setModel:]` was tried first and does **not** fire per swipe. Measured afterwards: a date appears on most later videos and is never another video's; on some it still does not appear (the author row is not found in time), which is "no date", not a wrong one. The tap was never affected: it re-resolves from the rail's controller. **0.32.1, the date missing on some videos (2026-12-02) -- three faults found by dumping the live author rows, not by theory.** (1) The "remove a date drawn elsewhere" step used `viewWithTag:`, which searches the whole subtree, so asked from the row's parent it removed the label *inside* the row on every second bind; the label was never rebuilt. (2) The row is filled after it is bound (a name can be one character wide at first), so the date is measured again when the row lays out (`AWEPlayInteractionAuthorView -layoutSubviews`) and by a retry that restarts at every bind (12 x 0.25 s); the retry counter had only been reset when the date showed. (3) The name is measured as the visible labels and pictures in the row (`SCITTCollectRowLeaves`), not as the name button, so emoji, Arabic names, verified badges and collab pills are covered; when a crowded row leaves under 90 pt the date alone is drawn. TikTok's own "Not interested / Interested" card hides the author row, so it shows no date. Seen on 13 consecutive swipes in the simulator. The retry timer that re-resolved models nobody was looking at (`watchModel:`/`retryPending`, which also attached the *last* captured id and date to whatever it resolved) and the `captureModel:` entry are gone: a video is resolved when shown (`settledItemForModel:`) or tapped.
  **Closed (the owner, 2026-12-10): the freeze was TikTok's own and has gone.** What follows is what was measured while it was open; it is not an open fault.
  **The freeze depends on the phone's language (the owner, 2026-12-02): it happens in Arabic and not in English** (a friend's phone is English and never froze; his own phone, switched to English, did not in an hour of use). Looked at in the simulator in Arabic on a fresh install (12 swipes, a 40 s `sample`): the date, button, save and copy menu work and mirror correctly; **our dylib is 0.6% of the main thread's samples**; the heavy users of the runtime lock are TikTok's own telemetry threads (`ttkcpustatus.detect`: `NSArray valueForKeyPath:` -> `NSKeyValueMethodForPattern` -> `getMethodFromListArray`; `com.heimdallr.perform` and `com.heimdallr.ttnet`: `methodSignatureForSelector:`), and the one place our main-thread code waited on the runtime was `UIWindow -sendEvent:` (the touch follower's own extra `hitTest`, now `touch.view`). **Not reproduced and the cause is not known**; a miss in the runtime (`respondsToSelector:`, `class_getInstanceMethod`) is not cached, so every one on a layout path is paid under the lock: the rail's `-model` question is asked once per class now. The next evidence is a sysdiagnose taken while it is frozen (both volume buttons and the lock button for about 1.5 s): it names the main thread's stack and the thread that holds the lock. **Also found while sampling the simulator (main thread, `sample <pid>`): the main thread blocked on the ObjC runtime lock (`objc_lookUpImpOrForward` -> `os_unfair_lock_lock_slow`) behind a TikTok thread (`com.ttk.perf.0vv.queue`, `NSKeyedUnarchiver`) spinning inside `getMethodFromListArray`, once, at launch, after reinstalling over an old data container.** That is the signature of the owner's freeze (the main thread stuck while media goes on) but nothing of ours is on either stack, and it did not repeat in later launches; recorded as a lead, not a cause. The dead "Base" surface (`AWEAwemeBaseViewController -setModel:` placing a button, off since it crashed the app three times) is deleted with its preference, and the feed-cell fallback is installed only when the build has no rail (it hooked every cell's layout to do nothing).
- **TikTok 47.8.0 (0.31.1, 2026-11-24): "do not repeat a video" had been dead since the player class was retired, and no check said so.** `objc-diff --check` found nothing (every hooked selector still existed on a class that still existed) because `TTVideoEngineOwnPlayer` was only *skipped* by its own install loop; the three other classes the feature held are in the build and are simply not what the feed's video asks any more. **A feature made of "hook every class that could own this" fails by silence when the owner moves.** Found by diffing the class dumps of 47.1.0 and 47.8.0 (`TTKMainOwnPlayer` has 491 of the old class's 504 methods), fixed by also holding `TTKMainOwnPlayer` and `TTVideoEngine` itself, and **measured in the simulator both ways** (the progress bar of a finished video stays at the end with the switch on, wraps with it off; the report's per-class tally says `TTVideoEngine` took the 8 requests and `TTKMainOwnPlayer` none). The TikBot button showing at the bottom left of the screen on the owner's phone is a second silence of the same kind: 47.8.0 gave the element a Tako entry plugin and relay component, so refusing the two "should show" answers no longer decided whether the *view* is built; the button itself (`AWEFeedTikBotButton`) is now refused as well, and the Tako entrance plugins that did not exist in 47.1.0 (`FeedTakoEntryPluginImpl`, `TabDataCenterTakoEntryPluginImpl`, `TikTokTakoEntryInnerService`) are answered. **The TikBot button never appears for a signed-out simulator account, so that half is not seen on a screen.**
- **Clean-up, comments and one confirmation (0.27.0) — ten switches, all off, from OSTikTok's public feature list and nothing else of it (`docs/investigations/ostiktok.md`).** Every gate was read from **47.4.0's own `MusicallyCore`** and asked of `callers.py` before it was hooked, then installed on 47.1.0 in the simulator. What the reading found that a list of names would not have:
  **a gate can have several implementers and the one that matters is Swift** (`shouldShowTakoEntranceWithAwemeModel:referString:playlistPreviousPage:` is declared by two ObjC classes *and* `FeedInteractionTakoEntryPluginImpl`, which the layout code and `TTKFeedTikBotHelper` read; on 47.1.0 that class is absent and the report says so — "installed beside a skipped" is the design working); **every floating promotion goes through one door** (`TTKPendantUIManager -tryAddPendantWithController:inContainer:`, called by the normal and the timer controllers), so one refusal covers the lot; **the search history cannot be hidden at its getters wholesale** — the manager's `p_…` readers are what saving merges into, so only the public `fetch…` family answers empty (a mutable array, in case a caller appends) and saving is untouched (seen in the simulator: switch on → empty page, off → the query is back); **TikTok already contains comment search and translate-all behind server flags** (`+[TTKABTest searchCommentIconEnabled]`, `AWECommentsTranslationController -isTranslationButtonDisplayEnabled`), so those two switches only answer yes — a second implementation was not written, **and neither has been seen on a screen** (a signed-out feed shows no search icon in the comment panel; whether the server serves them is TikTok's). Seen in the simulator, on 47.1.0 with no account: a survey and a mask update were refused on the first scroll (`surveys refused 1`, `mask not built 1`), and the comment-like and comment-dislike sheets appear with the heart unchanged before "Yes". **Not built in 0.27.0:** comment-sticker download (built in 0.28.0, next bullet — the disassembly was nameless stubs, the *running* app was not) and PiP (the owner's call). The search-feed date overlap seen here is fixed in 0.28.0.
- **0.29.3 -- 0.29.2's report named both causes.** **Keyboard:** on iOS 16.1 the body is a `UIKBBackdropView` (layers `[UICABackdropLayer, 3 filters]` + a `_UIVisualEffectBackdropView` subview) inside `UIKBInputBackdropView`, key caps in another branch; a view's `backgroundColor` is under its sublayers and a backdrop layer paints over it, so the colour arrived ("made black 18") and nothing showed. 0.29.3 puts an opaque black **`CALayer`** (zPosition 1000) over the body backdrop only (parent `UIKBInputBackdropView`); the 33x46 `UIKBBlurredKeyView` ones are untouched. **A first version added a `UIView` with `addSubview:` and ended TikTok at the first keyboard in the simulator: there this class is a `UIVisualEffectView`, whose `-addSubview:` throws -- never add a subview to a hooked system view of unknown class, a sublayer cannot throw.** Seen black with keys visible in the simulator; whether the layer covers the iOS 16.1 filters is an inference from the report, not seen. **Hold:** it works on the phone (`menus offered 4, on a download button 4`; the first report's "reached 0" was no deliberate hold in that launch, not a fault); the audio row appears only with its own switch (`audio_save`, new key, default off), so the report now prints both switches and the titles on the last menu. A report that says "offered" without saying what was offered is a count, not a diagnosis.
- **0.29.2 -- a diagnostic release; the phone's report said the hooks run and the effect is absent.** On TikTok **47.6.0**, iOS 16.1, 0.29.1's Status report read `Keyboard: backdrop colours set 10, made black 10, arrived and made black 6` beside a keyboard that did not look black (so the colour reaches `UIKBBackdropView` and that view is not what is seen -- iOS 27 in the simulator draws it differently), and `holds begun 22, reached half a second 0` (the timer starts and none survives, with the audio switch on: it is read at the touch's start). Neither is explained from this machine, so 0.29.2 changes no behaviour: every way the hold timer can be stopped is counted apart (drift over 12 pt, lift, second finger, system cancel, plus the longest finger-down and farthest drift), and the first four keyboard backdrops are described (class, size, layers, views, parents, siblings). **Seen in the simulator only:** the counters move as expected, the keyboard is still black, no crash. The next report from the phone decides. Do not guess a third fix first.
- **0.29.1 -- the owner's phone said three of 0.29.0's six did not work, and one was a misreading.** (1) **"A video's sound as a voice message" was the wrong feature**: he meant *saving* a video's sound. It is now one row, **"Save audio"** in the hold menu (`Features/Audio/SCITTAudioSave.m`, switch `audio_save`): the video's own track as `.m4a` through the share sheet when the item for *this* model has links, else the post's own sound file by its real container; two rows (video / post sound) were merged at his request because they read as the same thing. Seen in the simulator: the row, the share sheet over a real 398 KB MP3 (post-sound path); **not seen:** the video-sound path (simulator videos do not resolve) or any device. **The simulator found a real bug a log could not: `+[SCITTDownload topViewController]` goes through the banner's host view and is nil when no banner is up, so the sheet said "nowhere to present"** -- and `log show` on the simulator did not display my `NSLog` lines at all (the pasteboard/temp-file breadcrumb did): **when a log is silent, put the breadcrumb where you can read it (a file in the app's `tmp`) instead of concluding the code did not run.** (2) **Black keyboard** read only the backdrop's own trait; it now also asks the current and the screen's trait and applies at `-didMoveToWindow`; **seen in the simulator**, black over TikTok's white search page. (3) **Recalled mark:** the bubble tint alone was invisible on his phone, so the "recalled" prefix is always written and both `bubbleLayer.fillColor` and `bubbleView.backgroundColor` are tinted; not seen. Delete confirmation and undo **worked on his phone** (2026-11-09).
- **0.29.0 -- six things from reading VibeTok in full (`docs/investigations/vibetok.md`), and the jailbreak row removed. Compiled and installed in the 47.1.0 simulator (every group reports "installed"); none seen working on a screen -- direct messages need an account.** Nothing was copied (the owner allowed it; a licence is the author's to give).
  **(1) Recalled messages persist and the bubble is tinted.** `SCITTRecalledStore` (plist, 500 entries, atomic debounced writes, 16 KB per content, host-tested) keeps `serverMessageID -> {date, content}` so a message stays visible across launches; the content is read at `TIMOMessage -setRecalled:` (which now stores NO, getter *and* field) and handed back from `-content`. **47.1.0 draws a text message in `AWEIMTextMessageCellView`, not `AWEIMTextMessageTableViewCell`** (absent from that build; VibeTok's hook is dead there): the bubble is a `CAShapeLayer` (`bubbleLayer`) filled by `-p_setBubbleLayerColor`, and the cell is reused, so the original fill is kept on the cell (`%property albrhiTintOriginal`) and put back whenever the message in it is not a recalled one. A recalled message is **drawn by `_recallInlineCellViewModel` when `AWEIMMessage -recalled` is YES**; ours answers NO at the SDK object (`TIMOMessage`), so the text cell is the one that appears. The text badge stays as the fallback only where the tint cannot install.
  **(2) Typing indicator off:** `TIMInputStatusManager -sendInputStatusWithConversationID:inputStatus:` is `v28@0:8@16i24` (an `int`, not VibeTok's `long long`).
  **(3) Confirm before delete, and an undo sheet, at a different door from the reference's.** VibeTok asks at the data layer (`AWEIMMessageDataController -recallMessage:completion:`); a caller scan (`docs/investigations/na9-scripts/callers.py`, selector -> owner) shows that method is reached from `AWEIMMessageDeletionComponent -deleteMessageForMe:`, and `-undoDeleteMessage:completion:` from `-recallMessageForEveryone:` (attribution is "the nearest preceding Objective-C method", a hint: ByteDance's code is outlined and `objdump` of it is unreadable). The component's two methods are what a tap runs, so the question is asked there. **`willDeleteMessage:` is the data controller's *notification* (`p_notifyWillDeleteMessage:` loops its observers); VibeTok replaces it with an alert and never calls the original, which is not done here.** What `-undoDeleteMessage:` does to a message deleted for me is **not known**: the sheet says "asked", the report counts offered / tapped, and the argument is verified to be an `AWEIMMessage` before it is sent.
  **(4) Exact counts come from the component that draws them** (`TTKProfileExternalUserRelationInfoFollowerComponent -getFollowerCount` and `...LikeComponent -p_getLikeCount`, `q16@0:8`, gated by TikTok's own `p_shouldShow…Count`), written after `-updateUI`, only above zero. **"Right for every account" is not claimable:** a second layout (`TTKProfileUserRelationInfoComponent` + one `...InfoItemComponent` per number, `socialStatisticFormatWithType:enterFrom:`) is an experiment, is not rewritten, and a count-only hook reports how often it is drawn.
  **(5) Black keyboard:** `UIKBBackdropView -setBackgroundColor:` -> black when the backdrop's own traits are dark. TikTok's search field keyboard is light, so the black was not seen.
  **(6) A video's sound as a voice message:** a row in the download button's hold menu prepares the first 60 s as `.m4a` and arms **one** swap at `AVAudioRecorder -stop` for 15 minutes (VibeTok's switch is permanent: every recording while it is on is replaced). `SCITTHoldMenuWanted()` opens the menu if either `copy_menu` or `voice_from_video` is on.
  **(7) The jailbreak switch is gone** (`bypass` key, the Protection section's only row, deleted; the panel's per-app switch still stands every answer down). **`+[IOSSecuritySuite amIJailbroken]` and `-[NSObject jailbroken]` are back unconditionally, by the owner's decision** -- measured first: neither string exists anywhere in `MusicallyCore` 47.1.0 (a `strings` pass over the 877 MB image), so nothing sends them there; the cost 0.24.0 named (every object now answers `respondsToSelector:@selector(jailbroken)` YES) is real. **Not done, deliberately:** VibeTok's story-seen hook on `TTKStoryMarkReadService -markAsRead:` (Swift class, §5.4 above), its search-history wipe at launch, its permanent voice swap and its unconditional ad filter that returns nil from `-init`.
- **The date (and the button's file) came from `recent.firstObject`, which is the newest capture and not the video on screen (0.28.1).** The feed also captures the videos around the visible one, so a neighbour captured after it put its date under the wrong video; found by logging every capture in the simulator (the same model captured over and over while another was on screen), with `createTime` checked against the time inside the video id (`id >> 32`, a free ground truth: it agreed to within seconds on every capture, so the value was always right and only the pairing was wrong). **The fault itself was never seen on a screen**, so the fix rests on the log and the code. `+[SCITTMedia itemForModel:]` finds an item by the model's own `itemID`; with none found the date is hidden, never borrowed. **"Newest" and "visible" are two questions: ask for the item of the model in hand.**
- **Comments and the date (0.28.0) — a sticker row, a copy without the name, and one date instead of two. Measured in the simulator on 47.1.0, signed out; nothing on a device.**
  **How the video comment panel's menu is built, found by running it, not by reading it** (the disassembly of these handlers is nameless `objc_msgSend$` stubs and a probe was cheaper): a long press creates a `TTKCommentListRowActionContext` (`selectedComment`, `comment`, `isLongPressPanel`) and a list of `TTKCommentListRowAction…Handler`
  objects (Report, Translation, Copy; and the Swift `…SavePhotoHandler`, `…SaveStickerHandler`, `…PhotoToStickerHandler`); each answers `isBasicRequirementEnabled` / `isInteractionEnabled` / `isManagementEnabled`, and **the panel draws a cell from `longPressTitle` and `longPressIconImage` and calls `didSelectedCell`
  on a tap.** The `TUXActionSheetAction` each handler also builds (`makeActionItem`, via `TTKCommentListRowActionItemFactory`) is the old action-sheet style: **a first version hooked it and the row appeared with TikTok's title and a tap that reached nothing of ours — the report said `offered 3, tapped 0`, "offered beside 0 tapped" being the finding, not a contradiction.**
  *Sticker row:* "Save photo" answers NO for a sticker (`hasSticker`, no `imageList`); the tweak answers YES for a sticker comment only and replaces that row's title, icon and tap there; **a comment with a photo is never touched, so its author's `allowDownloadPhoto` still decides.** TikTok's own "Save sticker" adds to the account's sticker favourites and saves nothing to Photos. Links are `stickerData.animatedUrl` and `.staticUrl`
  (`AWECommentStickerUrlStruct`: `high/mid/lowResolutionURL`, each an `AWEURLModel` with `originURLList`) — `.awebp`, which Photos refuses; the saver now turns a WebP with more than one frame into an animated GIF through ImageIO (a real sticker: **80 frames, 30 ms, looping, 498×498, "Saved to Photos"**) and a still one is saved as before. Host tests on two 188-byte fixtures.
  *Copy without the name:* the copy operation (`+[TTKCommentCopyOperation copyContent:tokenText:identifier:]`, called synchronously by `TTKCommentListRowActionCopyHandler -handleAction`) is given `@<nickname>: <text>`. **The 0.19.14 version cut "a word, then a colon" and a nickname is not a word** (`ابولين وليان🇾🇪🇦🇪 العامري`, `الـدبـلـومـاسـي 🇸🇦`, `Sophie_rose 🥀`): the name is *known* — the handler says which comment, the comment's model says its author's nickname and its text —
  and exactly `@` + nickname + the colon is removed; if the name differs, the comment's own text is used when the copied string ends with it after a colon; otherwise nothing is touched and the Status line counts it. Seen with the switch on (three comments, one with a flag and tatweel) and off (`@mahar muskan 🇵🇰🇸🇦804: …` unchanged). 12 host tests (a mutation of the exact-name route fails the first).
  *The date:* TikTok shows its own timestamp in some feeds (`AWEPlayInteractionAuthorElement.timeStampLabel`, `-shouldShowTimeStampLabel`; the search-result feed asked **5 times, wanted it 2, and the tweak held it back both times**), written at the place ours started. **Three states on one path, from screenshots:** no fix (`10-20` over `20 Oct 2026`), the layout stepping past a visible neighbour alone (two dates side by side), and the decision answered NO while ours is drawn (one date, with the time). The decision is answered only when the video has a `createTime` and the date switch is on;
  the layout fix stays as the net under a build whose gate has another name. **Not seen:** dark mode on the new row, the old action-sheet style, a press directly on a sticker (a small popover with TikTok's "Save sticker" only), any device.

### 5.5 YouTube Music (`tweaks/ytmusic`, in the suite)

Ported hooks (YTMusicUltimate, YTMEnhanced; GPLv3), the Premium claim deliberately not. **Synced lyrics** from six sources (LRCLib, Genius, MusixMatch,
NetEase, the video description, YouTube Music's own) with the wrong match discarded, romanisation, pinning, offset nudging, optional translation with
the user's own key (`YTMULLMCompleteJSON`, §4.7). **Saving a track** (0.7.0–0.9.0) through the download button the app already draws, without FFmpeg,
with a Downloads tab replacing the Upgrade tab and a player that behaves like the app's — **0.9.0 was the installer commented out since 0.8.4** (§4.4),
and the badge asked `YTMNowPlayingViewController` for `playerViewController`, which its parent `YTMWatchViewController` declares (two doors resolving the
same thing two ways; one resolver serves both now). The 0.8.x crash was a number: an `iconType` the app has no case for. Also: the Premium ad and
Upgrade tab hidden, background playback without the upsell notification, no autoplay radio, casting, true-black theme, speed control the app hides,
seek buttons, SponsorBlock for `music_offtopic` (off). The suite's `Conflicts` includes `com.dvntm.ytmultimate`. 34 host tests. **The tolerant parser that reads a model's answer as a JSON object existed twice (title normaliser, description extractor) and both copies ate the whole object when the fence's language tag was followed by `{` with no whitespace (```json{"a":1}```: the tag was read up to the next whitespace) -- found by writing the first test of it (`Test_ParseJSON.m`), when the copies were merged into `YTMULyricsParseJSONObject`.** Two copies of forty lines each carried the fault, and neither had a test.

### 5.6 Spotify (`tweaks/spotify`, built by hand, not published)

Ad blocking and podcast SponsorBlock carried over from EeveeSpotify (GPLv3) **without the Premium unlock** (§2); one line in one file is the only edit
to a ported file and it says so. Swift/Orion gotchas are in §4.7. **A hook installed before its target was confirmed** caused two crashes
(`AdBlockerGroup().activate()` without the `NSClassFromString("HUB…") != nil` guard; the missing `-D ROOTHIDE`), and ungrouped hooks ran regardless of
the master switch (the clean-share-link crash). Upstream's `writeDebugLog` wrote every message to a file forever; it goes to `NSLog` behind a switch that is
off (0.2.5). The panel has a detail page for it (`tweaks/panel/src/Spotify/`). There is **no publishing workflow** — an open decision (§7).

### 5.7 NextUp (`tweaks/nextup`, own package, GPLv3 port of NextUp 3 by Yves)

SpringBoard plus the media apps (Music, Podcasts, YouTube, YouTube Music, Spotify; SoundCloud arrived with NextUp 3 1.2) in one binary gated at runtime on host
process and iOS major — the logs of its several processes are why the ceiling is per process; eight display-side hook files cover iOS 14.2–26. **Confirmed working on iOS 16.1** — the first "it didn't work" was a jailbreak
with per-app injection and the media apps not enabled: the display side was up and no provider answered, and the log named it exactly (`kr=1102`,
`BOOTSTRAP_UNKNOWN_SERVICE`, `vendor/LightMessaging/bootstrap.h`) — the first question for any tweak spanning a system process and App Store apps. Its
libSandy fallback path bug is in §4.6. **Follow upstream by applying its own commits, not by re-copying:** 0.3.0 took 1.1.2 → 1.2 as `git diff` between the two
upstream commits through `patch` onto the renamed tree (every file but the two new SoundCloud ones applied cleanly — that is what keeping `NU*` names and
layout buys). What a diff cannot carry across is anything this port *replaced* (the preference pane), so a new app is a switch added by hand in
`SCINUSettingsController` (and its bit in the toggle table, which must match `NUPrefs.h`) plus strings; read upstream's `git log` first. `NUPrefs.bundle` is
resources only (name and path are load-bearing — `NULocalization.h` compiles them in; 27 `.lproj` including Arabic). **Its log is compiled in and off** (an
always-on log writes what is playing into `/var/mobile/nu/` forever; compiling it out left the first install undiagnosable), 128 KB per process. The master
switch is off until turned on (this port's change). It injects into SpringBoard — keep a way back in.

### 5.8 Watch (`tweaks/watch`, own package, MIT core by 34306)

**Confirmed on a device:** pairing works and the update hold is installed on all five selectors — `-manager:scanRequestDidLocateUpdate:error:` on
`COSSoftwareUpdateController`; `-startDownload:`, `-startDownload:passcode:`, `-installUpdate:`, `-installUpdate:passcode:` on `SUBManager` — every encoding
read off the device before a hook was written. watchOS 26.6 is refused, 11.x would be offered, and the page says Albrhi is the reason.

- The page tracks its wait in `-isExpectingScanResult` and `-hasReceivedValidFirstScanResult`, so the scan answer is replaced (nil update, the path `-noUpdateFoundOrIsComplete` exists
  for) rather than swallowed; `-checkForSoftwareUpdate:` is not on `SUBManager` in this build at all.
- **The version is read from the update** (`SUBDescriptor`: `-humanReadableUpdateName`, `-productVersion` 26.6, `-productBuildVersion` 23U67, `-downloadSize` a
  `q`), compared on the **major** (a string compare puts 26.6 before 9.5); an update whose version cannot be read is **let through** (a hold that fires when it
  cannot tell what it is holding is the coarse behaviour wearing a filter's name). Each selector decides for itself in its own `%group`.
- The Software Update page has **two shapes**: six rows while it offers an update; two rows and *no footer anywhere* once settled into "up to date" — the notice
  was stamped onto rows about to be thrown away, and three timed passes did not help because it was never timing. `footerText` is a property: a group that had no
  footer draws one when given it. The report keeps both shapes.
- Restart: **a full userspace restart** applies a pairing change (the limits are written once by SpringBoard and every process reads them at its next start); a
  respring leaves the Watch app and daemons holding what they cached. The report names which classes were present, what the hold installed and skipped, the version
  held, and whether the tweak ran in the Watch app at all — "a pairing that fails looks exactly like a tweak that never loaded".
- **The four sync features are not being built, and not for a technical failure**: photo sync and notifications already work automatically on a watch this tweak
  has paired, so the feature had no user left. "We could not" and "there was nothing to fix" are different conclusions. NanoPreferencesSync (`NPSManager`: 17
  methods incl. `-synchronizeNanoDomain:keys:` and `-synchronizeUserDefaultsDomain:keys:container:appGroupContainer:cloudEnabled:`; `NPSDomainAccessor`: 54, with typed accessors, `-copyKeyList`,
  `-domainSize`; both confirmed in SpringBoard) is where a later attempt would start; nothing has been written to a synced domain, deliberately.
  Sixteen guessed domain names all answered `0 byte(s), no keys` while the accessor was bound to a real pairing ID — a uniform zero across unrelated things is a
  broken measurement. The real names are in `/var/mobile/Library/DeviceRegistry/<pairingID>/` (`NanoPhotos`, `NanoMaps`, `NanoAppRegistry`, `NanoSystemSettings`,
  `NanoMail`, `NanoPasses`, `com.apple.carousel`, …); a synced domain is a row in `NanoPreferencesSync/database.db`, not a file.
- **Legizmo Moonstone 6.3 contains no dylib and no filter — it injects into nothing.** It is an app, a `mobile` LaunchDaemon (`legizmoappd`, started by
  `com.apple.nanoregistry.devicedidpair`) and `.lgzfix` plugins loaded into its own app; it controls watchOS updates **on the watch** by changing the asset-audience
  enrolment over IDS (`BSU-IDS`, `BSUChangeEnrolmentRequest`, `assetAudience`, `DeveloperSeed`/`CustomerSeed`/`PublicSeed`). `LGZHephaestusScopeIdentifier` is a
  label for its own UI, not an injection target; "unsupported" (`BSU_CURRENT_SEED_CELL_UNSUPPORTED`) is Legizmo's own screen — **a screenshot of a screen is not
  evidence of where that screen lives.** Holding from inside `com.apple.Bridge` is not disproven, only not what the reference does. Read for architecture only.

### 5.9 CarPlay — what it established, for whoever rebuilds it

- **The display mechanism is the app patching itself**, not SpringBoard reaching into another app: a dylib in the target app rewrites its own incoming CarPlay
  scene role to `UIWindowSceneSessionRoleApplication`; UIKit then resolves the app's real Info.plist scene configuration, and a bug crashes that one app.
  `carplay-cast`'s `SBSceneManagerCoordinator` hosting is the old CarBridge-era mechanism, abandoned when CarPlay's UI left SpringBoard.
- **Admission is LaunchServices on iOS 15–17 and CarKit on 18+**, and one build must gate on the version (running the 16/17 hooks on 18 puts SpringBoard into safe
  mode). On 15–17: the typed entitlement getters plus `-entitlementValuesForKeys:`, whose result is a private `LSBundleInfoCachedValues` — **tag that object, never
  replace it**, and the tag set holds weak references.
- **An app that ships its own CarPlay interface must be left alone** (rewriting a template scene after CarPlay built one throws inside
  `+[UIScene _sceneForFBSScene:…]` on every launch).
- `carsurf` by pavunato (no LICENSE — architecture only) carries a "do not retry" table, each row a device recovery: no global `LSBundleInfoCachedValues` swizzle,
  nothing hooked in `carkitd`, no fabricated entitlement dictionaries, no forcing `launchUsingTemplateUI = NO` on a genuinely native template app; **a visible icon is
  never proof, a real `UIWindowScene` is.** It also taught the grouped panel row: a two-process filter (SpringBoard, Camera) showed as two rows until
  `SCIPanelGroupIdentifier`/`Name`/`DetailController` collapsed it.

### 5.10 Panel (`tweaks/panel`)

**The page was redesigned in 0.11.0 (2026-11-09) and looked at in the simulator before anything was pushed (`tools/sim-panel/`, §3.6).** What a future edit must not undo: rows are drawn by `Design/SCIPanelCells.m` (a 44-point tile, own title and second line, mirrored once at the end for right-to-left; `PSTableCell`'s own title and image are hidden, not fought); **every app row has an icon whether or not the app is installed** (`SCIPanelAppTile`: the phone's icon when it really gave one, else a tile drawn in `Design/SCIPanelStyle.m` in the brand's colours -- stand-ins, nothing of another company's artwork is shipped; **the system answers an unknown app with a generic "no icon" picture, not nil, so an icon is compared with that placeholder before it is believed**); **updates are one section about Albrhi as a whole**, asked only on a tap and answered on the row; **no version numbers or "tested on" lines under app names** (the owner's request -- they live in the Guide, one card per tweak). Not touched: NextUp's and Watch's pages (separate bundles on the old shared `SCIPanelHeader`/`SCIPanelAppCell`). Measured: the iOS 16.1 runtime is unavailable here, so the look was seen on iOS 27, not on the owner's 16.1. **A `-Werror` unused variable only appeared in the device build (SDK 16.2), not in the simulator harness: build the panel for the device before pushing a change to it.**

Settings › Albrhi: a switch per patched app (opt-in), a master switch (default on), a guide **built from the device** (the same scan as the main page, so it cannot
describe a tweak that is not there), settings backup/restore through the share sheet (a file beside the preferences would be destroyed by the event it exists for;
what it holds is stated; a file that is not ours is refused whole), an update check **on a tap** (never on page load; takes the highest published version rather
than the first listed; keeps "could not be reached" distinct from "up to date"), the Albrhi page itself never behind any gate (there is none now). Detail pages exist for Spotify, NextUp and Watch
(`tweaks/panel/src/{NextUp,Spotify,Watch}/`; NextUp and Watch also ship their own bundles). `SCIPanelScan` draws every row from whichever `Albrhi*.plist` filters sit beside
a dylib on the device, so a new tweak needs no panel change.

---

## 6. Licensing — removed in suite 1.95.0; what stayed behind, and what it taught

Albrhi had a licence layer from Panel 0.9.25 (enforced from 0.9.27): ECDSA-signed device-bound keys, short codes, a free week,
a seven-day token renewed from a Cloudflare Worker, store copies, and a native admin app on the owner's phone. **It was removed
because the owner decided Albrhi should be free** — every tweak, the suite and the standalone dylibs, with nothing to enter, renew
or check. Nothing else was meant to change, and **the way it was done is the point**: `SCIPanelAllowsThisApp()` — the one call every
tweak already made before installing a hook — stayed, and now asks only the master switch and the per-app switch (and answers YES in
a standalone build); so the only per-tweak edits were deleting a settings row and a localisation key. Build checks that demanded
the licence symbol now fail on it.

**What stayed behind — read this before switching anything off:**

- **The deployed Cloudflare Worker and its KV namespace are still running, untouched.** Installs older than 1.95.0 still enforce
  and renew against it; switching it off strands each of them (after the one-day grace they stop) until they update. Whether and
  when to switch it off is the owner's, and wants a last export kept first — **the KV namespace has no second copy** (the backup cron
  written in this repo was never deployed). The admin app that can export is still on his phone (`~/Desktop/Albrhi-App/*.ipa`); its
  source is in git history (`git log --diff-filter=D -- app/`).
- **The signing private key in `~/.albrhi/` still matters for the same reason**, and `.gitignore` keeps ignoring it.
- **`gh-pages` still serves `licence/revoked.json`, `licence/codes.json` and `/licence-panel/`** from earlier runs: the workflow no
  longer writes them, but the branch keeps what is there. Old clients treat a missing or non-200 revocation list as "nothing
  decided", so deleting them later is also safe; they were left because deleting is a decision and keeping costs nothing.
- Old tokens and stored keys remain in preferences, unread.

**Lessons that outlive the layer**, kept because they are about any gate, server or store:

- **Introduce a gate, prove it on a device, then enforce it** — one release that does both stops every existing install before
  a key exists to fix them with. Removing one is the same shape in reverse: keep the call, change what answers it.
- **Two defaults can point opposite ways on purpose**: the per-app switch reads absence as *off* (installing must not patch
  apps nobody asked about); the master switch reads it as *on* (nobody has pulled the handle). Both still hold.
- **A failed check is "nothing was decided", never a refusal**; only a 200 with real JSON counts as the server speaking.
- **No client-side check is unbreakable and none should be sold as such.** What a check buys is friction and revocation.
- **WebCrypto signs P1363 and `Security.framework` verifies DER**; the conversion does not fail loudly — it mints well-formed
  tokens every device refuses. Three signers existed and were made to agree byte for byte.
- **Workers KV**: `list()` returns at most 1,000 keys and a cursor (four callers read one page, silently, until a test that
  pages at three failed them); a delete lags about a minute and the list can return keys with no value; a write budget of 1,000 a
  day made a six-hour check-in sixteen writes a day for a phone with four patched apps.
- **A panel or a screen that lets you back in must never be behind the gate it controls**, and a control reading "turn the
  check off" is not a gate.
- **A trial is a convenience for honest people**, not a lock: any random-id scheme gives a second trial on a preference wipe.

---

## 7. Known state and open work

**The next-features round (2026-11-10, branch `next/features-1-9`, built in its own worktree).** New shared modules, each with a host test of its rule: `SCIFileName` (`@account - caption - id.ext`, 47 checks), `SCISafeLaunch` (two launches in a row that neither became active for three seconds nor left on purpose => Albrhi stands down and offers the way back; **seen in the simulator**: two killed launches, the third paused, "Bring it back" restored the Albrhi button), `SCICard` and `SCIWatchBudget` (TikTok: two choices, videos and minutes per day, off by default; **seen in the simulator**: the card after the limit, "keep going" granted ten more). **Finding that shaped them: in TikTok on an Arabic account every system controller presented over the app comes out mirrored (UIAlertController, the Files and Reminders sheets) -- reproduced with stock TikTok, no tweak in it -- so anything Albrhi has to say is drawn by `SCICard`, a view of our own, never a system alert.** **Instagram was deliberately left out of this round (the owner's call: not sure yet) and is excluded from safe launch too** -- a readable share name for it was written and then removed again; the idea is in the git history of the branch. Not done, and why: Instagram "start on Following"/"open on Messages" and X "no refresh at start" need a signed-in account in the simulator to be seen working (selectors alone are not evidence); DeArrow cannot be done in YouTube 21's element-based UI without reading how titles are encoded; a YouTube experiment-flag page means thousands of hooks at launch, against the launch rules in 4.3.

**Versions** (move these with the four numbers, not after them): Instagram **4.12.0** · YouTube **1.52.0** · X **0.23.1** · TikTok **0.34.0** · YouTube Music **0.10.2** ·
Panel **0.11.1** · Spotify **0.2.5** (unpublished) · NextUp **0.3.1** · Watch **0.6.1** · WhatsApp **0.5.1** (private repository, published here, 2026-11-17) · suite **1.135.0** (1.134.0 is the newest published).

**Confirmed on a device:** (2026-12-10, the owner) TikTok 0.33.0's welcome and what's-new screens and Instagram's deleted-messages log; the YouTube direct route (1.34.0) and, before it, the Download Centre tab, History, the in-player save button and the action-row Save;
Instagram unsent-message keeping and its badge (410), story-seen hiding (439), story/repost downloads; X's draggable button, Communities/Profile tabs and Hide Spaces
(0.18.4: the strip and tab hidden, a Space opens); TikTok's button, photo posts, the 1080p60 external route and the cell placement; NextUp on iOS 16.1 (Music, Podcasts,
YouTube, YT Music, Spotify); Watch pairing and the update hold (watchOS 26.6 refused); Instagram copy of a caption (long-press) and of a comment (the Copy button in its menu, 4.8.0); TikTok's profile-background editor (0.25.0); TikTok 0.29.0's confirm-before-delete and undo sheet (2026-11-09); on 2026-11-09 the owner reported all four of these "fine": TikTok 0.28.1's date, YouTube 1.49.3's Next starting a song from the top, the lock-screen sound card (1.49.0) and the dislike-counter button. **the panel's 0.11.0 redesign (2026-11-09): "works, with all its beauty, 100%" on the owner's iOS 16.1 phone**, so the iOS 27 simulator look held on 16.1 (icons the right size, the Updates row, the Guide cards). **Not confirmed:** Spaces removal at `-setTabViews:` separately; TikTok's
comment-media Save row and photo-as-clip on every video type; YouTube's playback-error recovery's reload budget in the wild; the 1.34.0 fallback path to the playlist for
a login-gated video.

**Instagram features whose 410 selectors are confirmed but whose mechanics are not read** (a reference tweak names them; the 410 binary has them; nobody here has decompiled what they do, so none is built): stop
infinite Reels (`IGSundialTemplateMediaCompositionContainerView -sundialVideoPlaybackViewDidStartPlaying:`), stories not auto-advancing (`advanceToNextItemWithNavigationAction:` on five classes — the argument that
tells a timer from a tap is unknown), mark-seen-locally with exclusions (`IGStorySeenState -setForceSeenIds:`, `IGStoryViewSessionSeenStateManager -hasSeenMediaId:forReelPK:`), save a post without the collection
picker (`IGFeedItemUFICellConfigurableDelegateImpl -feedItemUFICellDidTapSaveButton:`), Story-viewer search, Following as the default feed (`IGMainFeedDataController`, `IGMainFeedViewModel -isSecondaryFeed`).
**The next step is a decompiler pass over those functions in the 410 binary**: plain Ghidra headless with `Decompiler Switch Analysis` and `Decompiler Parameter ID` off (REA's CLI cannot switch them off); on a
243 MB binary it was started and stopped by the owner before it finished, so the time it takes is unknown. `tools/doctor.sh` prints the installed and the newest REA, to review it now and then.

**Open work** (owner's priorities, highest first): (1) extend the deleted-messages log (confirmed by the owner, 2026-12-10) to the MSYS delete path;
(2) **decide when to switch the old licence Worker off, after a last export** (§6 — until then installs older than 1.95.0 depend on it); (3) hiding the reels **seen** mark; (4) **publishing Spotify** — **set aside by the owner on 2026-11-09, "later"** (its own
workflow shaped like `buildnextup.yml`, or into the suite); (5) host tests for `SCIYTFragments` and TikTok's comparator (§3.5 says why they are not there); (6) the **WhatsApp
tweak** — postponed, Watusi 3's architecture already read; (7) CarPlay rebuilt from scratch in its own repository; **Nitro** (`github.com/ibrahim2100/nitro-fc`, a Chrome extension for the EA FC web app, local clone `~/Documents/GitHub/nitro-fc`) to become a tweak for the EA FC 27 Companion app (`com.ea.ios.fifaultimate`, minimum iOS 16.4 against the owner's 16.1) -- prepared 2026-11-08, nothing built, **postponed by the owner on 2026-11-09 until he has a new device** (the Companion needs iOS 16.4 and his phone is 16.1), then a decrypted IPA, plan and open questions in that repository's own `CLAUDE.md`; settings profiles; crash isolation that disables a faulting
feature rather than the whole tweak.

**Working agreement.** The owner works in Arabic and pushes **directly to `main`** (no pull requests; `gh` is installed and signed in as `ibrahim2100`). **Since 2026-10-26 the owner has authorised pushing finished, checked work to `main` without asking each time** (the checks, the four numbers and a local build first; never a force-push, and nothing outside `main`); CI results are still not read back unless asked, so say that a push was not verified. A diagnostic is written when asked for, never on its own. When a report says "worked" it was run on the device; when it was only compiled or run on this
Mac, say so plainly. The README is a map of what exists, not a second source of rules: update it when a tweak's visible features or versions change.

**When something does not work on a device:** (1) the tweak's diagnostics — read what actually attached; (2) Instagram's magnifier scans the live view hierarchy and names the
real classes; (3) the speech-bubble files a GitHub issue with the whole report. That loop replaced several rounds of guessing — use it first. The device answers what a
class dump cannot (`class_copyMethodList`), and a report line that is blank rather than wrong names the stage to look at.
