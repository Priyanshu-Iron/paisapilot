# PaisaPilot project page

The static landing page is in `public/`. Its logo, favicon and fictional screenshots come from `docs/branding/mark.png`, `app/web/favicon.png` and `docs/design/app/`. The social preview combines those assets with the site illustration. `demo.mp4` is the demo video, and `demo.jpg` its first scene. The browser loads the video only when someone plays it. The landing page has no client-side JavaScript. `/privacy/` is written by `app/tool/privacy_page.dart` from the policy in the app, so change it there. The web demo has its own install manifest. The judges' page, `/live/`, is a second Flutter build that can reach our gateway.

## Local review

From the repository root with Python 3.10+ and Flutter 3.50.4 on PATH, run

```sh
python3 site/check.py
bash site/build.sh
python3 -m http.server 8274 --bind 127.0.0.1 --directory site/build/preview
```

Open [the project page](http://127.0.0.1:8274/paisapilot/). For a landing-page-only review, the first check and opening `site/public/index.html` work without Flutter. Demo links require the combined build and HTTP server.

- At 320 px, 390 px and desktop widths, check text wrapping, navigation, keyboard focus and the privacy disclosure.
- Tab to the Today preview. Use the arrow keys to switch between English, Hindi, Bengali and Tamil. Check that the selected label matches the phone and that the controls follow their visual order.
- Open **What’s new**. The sample starts at ₹0. Select each source and check that the total changes to ₹120 and then ₹1,200. **Reset** should restore ₹0 without navigating or sending a request.
- Open the demo from the hero and platform instructions. Confirm the path is `/paisapilot/demo/` and requests stay on the local origin.
- On a cold load of the demo, delay the local script fonts by a few seconds. Check that the first frame of the language picker has no boxes and the console shows no blocked requests for external fonts.
- Go through setup in English, Hindi and one of the other languages. In the list, every name must show its own letters, not boxes. Turn on a UPI app, allow access on the pretend Android page, start the pretend trial, set a goal and play a sample alert. Ask for a category and check that the answer is called an example. **Use my own Sarvam key** must not show a box to type in.
- Tap **Skip to sample week**. Review a fictional entry, try a spoken expense with the written version and play a saved recording. Choose **Try Save with a month of payments** in the menu, match the refund, start a week, skip to its end and check the result. **Start again** and reloading both go back to the first page.
- Open `/paisapilot/live/`. Choose a **Saved example**, and check that it says it isn't live. **Read it live** and **Write it down live** work without a code while the gateway's [open samples](../gateway/README.md#open-samples) are on, and cost money. Your own image or voice needs an access code with `capture`. Use only made-up images.
- Open `/paisapilot/demo/` directly in a new tab. Confirm **Back to Home** stays visible above the app, takes keyboard focus and opens `/paisapilot/`. On a phone, check that the form fields stay usable with the on-screen keyboard open.
- After the release is published, download the APK and checksum from the page and confirm they match.
- Run `python3 site/check.py site/build/preview/paisapilot` to repeat the combined checks.

## Publishing

The workflow checks and builds on feature-branch pushes; only `main` can deploy. The repository's Pages source must be GitHub Actions. The workflow does not enable Pages. Flutter builds from a temporary copy of the web inputs in ignored `site/build/` using the locked dependencies and local CanvasKit. The demo has no gateway address. `/live/` has one, `https://paisapilot-gateway.onrender.com`, and its page policy allows no other. `check.py` fails on any other address and on anything shaped like a key or access code. No API key is needed.

Only the checked project directory is uploaded. The landing page and `/privacy/` are canonical and listed in the sitemap. The demo and `/live/` get a page-level noindex directive. The demo restricts connection and font requests to local resources. There is no host-wide robots file.

The Android button and checksum link point to the v0.5.3 GitHub release. `check.py` requires both exact URLs and rejects any other outside link except the repository. It doesn't go online, so publish the release files before pushing the page to `main`. For a new version, update `RELEASE` and `DOWNLOADS` in `check.py` together with the links, version and file size in `public/index.html` and the main README.
