# Security

Otter opens your files and runs programs from other systems. A hole in it matters, so thank you for looking 🙏

## 🔒 Report a vulnerability privately

Please don't open a public issue for a security problem.

Open the **Security** tab of this repository and click **Report a vulnerability**. Only the maintainer sees it.

A good report has:

- What an attacker can do, and what they need first.
- The steps to reproduce it, with the platform and Otter's version.
- A proof of concept, if you have one.

I'll answer within a week, keep you posted while it gets fixed, and credit you in the release notes if you want.

## 🧭 What's in scope

- Another app on the phone reaching Otter's files, its Linux or Windows programs, or its sockets.
- A download that Otter accepts although it was changed: Debian's packages, or the Windows image.
- Otter leaking notes, file contents or terminal output to logs, other apps or the network.
- Otter's windows showing on a monitor while the phone is locked.

## 🙅 Out of scope

- What a program you run in Debian or Windows can do inside Otter. PRoot and PocketNT let programs run; they don't lock them in. Such a program can read Otter's own files and use the network.
- Attacks that need the device unlocked in your hands already.
- Bugs in Android, Debian or Windows themselves.

## 📦 Supported versions

Only the latest release gets security fixes.
