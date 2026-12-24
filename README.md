# WhatsApp Touch Bar

<p>
  <img alt="macOS 26+" src="https://img.shields.io/badge/macOS-26%2B-141413">
  <img alt="Touch Bar MacBook Pro" src="https://img.shields.io/badge/Touch%20Bar-MacBook%20Pro-141413">
  <img alt="Swift, no dependencies" src="https://img.shields.io/badge/Swift-no%20dependencies-2f8f5b">
  <img alt="Suggested replies are made on your Mac" src="https://img.shields.io/badge/replies-made%20on%20your%20Mac-2f8f5b">
  <img alt="MIT licence" src="https://img.shields.io/badge/licence-MIT-141413">
</p>

**WhatsApp on your MacBook Pro's Touch Bar.** Tap a reply, fix your grammar, answer a call or
get the point of a long announcement, without reaching for the mouse.

<p align="center">
  <img src="docs/demo.webp" width="100%" alt="Animation of a chat on a MacBook with its Touch Bar and keyboard: tapping Yes to reply, picking a suggested word while typing, fixing the grammar, accepting and muting a call, then shortening a long announcement">
</p>
<p align="center"><sub>An illustration with a made-up chat. The pictures further down are photos of the real Touch Bar.</sub></p>

It opens when WhatsApp opens and quits when WhatsApp quits. While you're in another app you keep
your normal Touch Bar, unless a WhatsApp call comes in.

**Install it** by pasting this line into Terminal (you need [Homebrew](https://brew.sh)):

```sh
brew install ayuslharora/tap/whatsapp-touchbar && brew services start whatsapp-touchbar
```

Then open WhatsApp and [allow the app in System Settings](#install).

[Features](#what-you-get) · [What you need](#what-you-need) · [Install](#install) · [Privacy](#privacy) · [Uninstall](#uninstall)

> An unofficial, independent project. It is not affiliated with, endorsed by or supported by
> WhatsApp or Meta.

## What you get

### Suggested replies

![Suggested replies: Thank you, Thanks, Means a lot](docs/replies.png)

Up to three short answers to the newest message. A tap puts one in the message box, for you to send
or change. If nothing fits, none are shown. They come from a built-in list and from Apple's on-device model, so **your chats aren't
sent anywhere to make them**.

**An AI button, if you want one.** Open WhatsApp Touch Bar from Spotlight, add a free
[Groq](https://console.groq.com/keys) key and turn on the switch. One-to-one chats then get an **AI** button beside the replies. Tap it, and an
open model picks from a list of common replies and writes some of its own, usually in about half a second.
The window counts which kind you choose. Nothing is sent until you tap. [What is sent](#privacy)

**They get closer to what you'd say.** Each kind of message has more replies than fit on the bar. The
ones you tap, or type yourself, move to the front: send "gn" a few times and "Gn" is offered at night.

### Words as you type

![Fix on the left, three word suggestions in the middle, Send on the right](docs/writing.png)

macOS suggests the next word, or finishes the one you're typing. If your spelling is far off, the app
also looks for words that sound the same, so "nolej" offers "knowledge".

**Hinglish is welcome.** "yaar" isn't "corrected" to "year", and typing "paun" offers "paunga".
**It learns your words.** Names and words you use often come up as you type.

**Tap Send** to send. **Hold it** to schedule the message, as in WhatsApp.

### Fix

![A draft being fixed, then Undo, Change it and Send, then the styles: Fix, Polite, Friendly, Shorter, English](docs/fix.png)

Corrects the grammar and smooths the flow, but keeps it sounding like you: lowercase stays
lowercase, and Hinglish stays Hinglish. Choose a plain fix or a style: **Polite**, **Friendly**,
**Shorter** or **English**. To ask for something else, end your draft with `//` and a note:

```text
can we meet tomorrow // say sorry for the late reply
```

Nothing is sent until you tap Send, and **Undo** brings your draft back. Fix uses Claude Haiku
through [Claude Code](https://claude.com/claude-code). It's the only feature that needs it.

For a much faster Fix, add a free [Groq](https://console.groq.com/keys) key: open WhatsApp Touch Bar from Spotlight and paste it. Fix then
asks gpt-oss-120b on Groq first, and Claude only if that fails. You can add several keys: if one is
over its limit or stops working, the next is tried. Groq sets limits per account, so keys from the same account
may not add more. They are kept in `~/.config/groq/key`, one per line, which only you can read.

### Calls

![An incoming call with Decline and Accept, then the call controls: Mute, Camera, Share and End](docs/calls.png)

**Accept** or **Decline** from any app. During a call, while WhatsApp is in front, you get the
microphone, camera, screen sharing and End.

### Delete

![Delete this message? For me, For everyone, or cancel](docs/delete.png)

The bin picks your newest message and opens WhatsApp's own question. Nothing is deleted until you
choose **For me** or **For everyone**.

### Groups where only admins can write

![Read aloud, Short version and Mute, then a one-line summary, then the choice of how long to mute](docs/announcements.png)

- **Read aloud** speaks the newest announcement with a voice on your Mac.
- **Short version** gives you its main point in one line, made on your Mac.
- **Mute** silences the group for 8 hours, a week or always.

## What you need

- A **MacBook Pro with a Touch Bar**, running **macOS 26 or later**.
- **WhatsApp for Mac**, set to English. The app finds buttons and messages by their English names.
- Apple's **Command Line Tools** for macOS 26, because the app is built on your Mac: `xcode-select --install`.

Two features need a little more:

| For | You need | Without it |
|---|---|---|
| Replies that fit any message, and better summaries | Apple silicon with **Apple Intelligence** on | Replies from the built-in list, and the announcement's own words |
| Fix | **Claude Code**, signed in, which counts towards your Claude usage. Or a free **Groq** key | Everything else works |

## Install

**1. Install it** with [Homebrew](https://brew.sh):

```sh
brew install ayuslharora/tap/whatsapp-touchbar && brew services start whatsapp-touchbar
```

**2. Open WhatsApp.** The app opens with it, now and every time.

**3. Allow it** in **System Settings → Privacy & Security → Accessibility → WhatsApp Touch Bar**. It
uses this to read the open chat and to press WhatsApp's buttons for you.

`brew services` only tells macOS to open the app when WhatsApp opens. Nothing runs while WhatsApp is
closed. To update, run `brew upgrade whatsapp-touchbar`. macOS may then need you to remove the app
from the Accessibility list and add it again.

<details>
<summary>Building it from source</summary>

```sh
git clone https://github.com/ayuslharora/whatsapp-touchbar && cd whatsapp-touchbar
make install
```

This puts the app in `~/Applications` and sets it to open with WhatsApp. To update, run `git pull` and
`make install` again. Use either this or Homebrew, not both.
</details>

<details>
<summary>Keeping the permission when you build from source</summary>

macOS ties Accessibility to an app's signature. If your keychain has a code-signing certificate named
`ClaudeTouchBar Local Signing` (self-signed is fine), `make` uses it and the permission survives every
rebuild. Without one, each changed build counts as a new app. Run this, then allow it again:

```sh
tccutil reset Accessibility dev.local.WhatsAppTouchBar
```
</details>

## Privacy

| What | Where it goes |
|---|---|
| Suggested replies, words, summaries | Stay on your Mac |
| **The AI button** (off at first) | **The last 6 messages of the open one-to-one chat go to Groq**, only when you tap it. The sender's name isn't added, but names inside a message are sent. Links, email addresses and numbers of 4 or more digits are taken out, and so are messages that mention passwords or codes. Groups are never sent |
| **Fix** | **Your draft and your note go to Anthropic**, through your own Claude Code, only when you use Fix. **If you added a Groq key, they go to Groq**, and to Anthropic only if Groq fails. The rest of the chat is never included |
| Read aloud | The Mac's own `say`. If you have a command at `~/.local/bin/speak`, it gets the text instead |

- The app itself goes online only for Groq: for Fix, for replies when you tap AI, and to check your keys. It has no analytics and no account.
- It doesn't save your messages. It reads what WhatsApp shows on screen, in memory only.
- **It does save the words you use**, so it can suggest them: single words from messages you send, in
  alphabetical order with a count. No sentences, chats, numbers, links or times. A short reply is
  counted only if it matches one on the built-in list. With the AI button, it also counts how often you choose each kind. The file is `~/Library/Application Support/WhatsAppTouchBar/habits.json`. To make it
  forget, quit WhatsApp and delete that file.
- It looks at the newest few messages in the open chat, not your whole history.
- While WhatsApp is in front, a key press tells it to look again. It ignores which key it was.

## Good to know

- **It's early.** It has been tested on one Mac: a 13-inch M1 MacBook Pro with macOS 26.0.
- **A WhatsApp update can break buttons.** The app works through WhatsApp's window, because there is
  no official way to control it.
- **It relies on a private Apple API** to show the bar over other apps. If a macOS update removes it,
  the app quits and you keep your normal Touch Bar.
- **Suggestions can be wrong.** Read a reply, a fix or a summary before you rely on it.

## Uninstall

```sh
brew services stop whatsapp-touchbar && brew uninstall whatsapp-touchbar
tccutil reset Accessibility dev.local.WhatsAppTouchBar
rm -rf ~/Library/Application\ Support/WhatsAppTouchBar    # the words it learned
```

If you built it from source, run `make uninstall` instead.

## For developers

It's plain Swift and AppKit, with no dependencies. The word list in `Resources` comes from
[SCOWL](http://wordlist.aspell.net), under [its own licence](Resources/word-list-license.txt).

```sh
make                  # build only
APP=build/WhatsAppTouchBar.app/Contents/MacOS/WhatsAppTouchBar
$APP --selftest       # checks the logic, without touching WhatsApp
$APP --preview call   # shows one layout for 2 seconds; also: writing, styles, ringing, readonly
```

The animation at the top is drawn by `docs/demo/demo.html`. `python3 docs/demo/render.py` turns it into `docs/demo.webp`.

## Licence

[MIT](LICENSE). WhatsApp is a trademark of its owner. The name is used here only to say what the app works with.
