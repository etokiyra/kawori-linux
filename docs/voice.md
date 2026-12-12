# Kawori voice

Kawori should read like a person wrote it. Specifically, a person who builds
the thing, has opinions about it, and does not have a marketing department.

This guide applies to the website, the docs, the installer, the live image and
the error messages. It is not a suggestion. If a sentence sounds like it was
generated to fill a card, rewrite it.

## The three registers

### Website

Talk to someone who is curious but not yet convinced. Be direct. Give them a
reason to care, then tell them what is broken. Short paragraphs. Concrete
details. Jokes are allowed when they reveal something true.

The website can have a point of view. It should not sound like a product page.

### Documentation

Talk to someone who is already using Kawori or trying to build it. Lead with
the command, the file or the failure. Explain the reason after the fact, not
before it. Cut the throat-clearing. "Run this. It does X. If it fails, check Y."

Documentation can be dry. It should not be cute.

### Terminal

Talk to someone who is standing at a console at 2 a.m. with a broken disk.
Be brief. Say what happened, what it means, and what to do next. No jokes in
error paths. No ASCII speeches. No "Oops!".

## Rules

1. **Be specific.** "The installer writes the remote repository before the
   local ISO snapshot" beats "the installer is designed for flexibility".
2. **Use real numbers and names.** Versions, paths, commands, package names,
   error strings. If you do not know the number, do not invent one.
3. **Vary the sentence length.** Three medium sentences in a row is how
   corporate copy happens. Mix short and long.
4. **Say the trade-off.** Pre-alpha means things break. LUKS2 root works;
   encrypted `/boot` does not. Hyprland is supported; niri is not. Do not
   sand the edges off.
5. **Have an opinion, then support it.** "We use OpenRC because it is small
   enough to understand" is a position. "We use OpenRC for a modern, flexible
   init experience" is fog.
6. **Do not explain the joke.** If a line needs a wink after it, delete the
   line.
7. **Do not repeat the status on every page.** Say "pre-alpha" once, where it
   matters, and move on.
8. **Write for a human's attention span.** A page can be long. A paragraph
   should not be.

## Banned habits

These are the tells that make the current copy read like a model wrote it:

- three-item slogans stacked on top of each other;
- "not X, but Y" used as the main sentence structure;
- "honestly", "actually", "simply", "just", "really" as filler;
- "whether you're a beginner or a power user";
- "empower", "seamless", "effortless", "unleash", "elevate", "robust",
  "cutting-edge", "next-generation", "game-changing";
- "in today's fast-paced world" and every cousin of it;
- rhetorical questions followed by the answer nobody asked for;
- the same disclaimer pasted on five pages;
- em-dash pileups used to simulate rhythm;
- self-aware jokes about how the page is written;
- "the code wins" as a substitute for fixing the docs.

## FAQ rules

The FAQ is allowed to be angrier than the rest of the site. It should still be
useful. A good FAQ answer does three things:

1. answers the question in the first sentence;
2. gives the real reason, including the ugly part;
3. tells the reader what to do if they disagree.

Good targets: systemd's scope creep, age-verification plumbing, telemetry,
corporate distro decisions, AI slop, package-manager complexity, the "just use
Arch" reflex, the Wayland transition, the GNOME fork problem.

Say what Kawori endorses and what it refuses. A reader should be able to tell
where the project stands on systemd, telemetry, account walls, AI and release
signing without reading between the lines.

Bad targets: users, volunteers, individual maintainers, other distributions'
users, people asking honest questions. No harassment. No invented facts. No
"we're legally required to" jokes.

Donation copy follows the same rule: optional means optional. No guilt, no
countdowns, no scarcity, no "supporters only" features, no implying the project
stops without money. Say what it pays for, thank people once, and move on.

Sharp is good. Mean is not. Being wrong is worse than being boring.

The humour should be dry, not zany. One good line can carry a page. "Cults have
budgets and better merch" is the benchmark: short, a little dark, and it lands
because the answer before it was honest. Do not stack jokes. Do not explain
them. Do not turn an error message into a bit.

## Before and after

Before:

> Kawori is a simple and practical distribution built on Artix. It keeps
> pacman, native OpenRC and the rolling Artix base, then adds a guided
> installer, the Hanami desktop rice and a small signed overlay.

After:

> Kawori is Artix with an installer that does not make you read a wiki first,
> a desktop that is already themed when you log in, and a small package repo
> we sign. It uses pacman and OpenRC. There is no systemd underneath.

Before:

> Lean. Fast. Unapologetically yours.

After:

> Small enough to read. Yours to break.

Before:

> The installer is designed to provide a flexible, guided installation
> experience for users of all skill levels.

After:

> The installer asks where to put the system, formats it, and gets out of the
> way. Run it with `--dry-run` first.

Before:

> The project is pre-alpha, and several implementation details are still
> moving. If the code and the docs disagree, the code wins.

After:

> This is pre-alpha. Some docs are behind the code. If a command in here does
> not match what your system does, open an issue with the output.

## Review checklist

Before a page ships:

- [ ] Would a maintainer say this out loud?
- [ ] Is there a concrete noun in every paragraph?
- [ ] Is any sentence only there to sound confident?
- [ ] Are the status and version claims true today?
- [ ] Does the page repeat a disclaimer that belongs somewhere else?
- [ ] Does the FAQ answer the question before it starts performing?
- [ ] Are errors and warnings free of jokes?
- [ ] Did you read it with the previous page in mind, not in isolation?
