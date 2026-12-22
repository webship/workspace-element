---
name: element-scenarios
description: Write webship-js scenarios for an Element site (the web chat app with a local Matrix homeserver) in the Webship Workspace from phrases that exist — the step pack's steps by area (signing in and out, rooms and the room list, sending a message and the timeline, inviting a second account, accepting or declining an invite, the member list, the room settings, leaving a room), the accounts the build makes, the traps found on a real site, and four features that pass on a site built with the test settings. Use when writing or fixing a chat scenario, choosing a step for a room, a message or an invite, or turning a manual check of the chat app into a feature.
---

# element-scenarios

Scenarios for a site built with the Element plugin (`bash cmd-element-project.sh <site> --install --add-users`: the
web chat app and a local homeserver from their official open-source images, no federation, the accounts alice and bob)
in a container-based workspace (DDEV by default), tested with webship-js and `@webship-js/element-steps` once
`bash cmd-tools-testing.sh <site>` set the project up. Every phrase below exists in the pack or in webship-js; a
scenario names no platform.

## What the build gives the site

The accounts `alice` (display name Alice) and `bob` (Bob), in the users registry of `cucumber.js` with the
workspace's shared test password. The homeserver's name is the site's address, so Alice is `@alice:<site>.ddev.site`.
With `--install`: rate limits wide enough for a suite that signs in at each scenario.

## The session

```gherkin
Given I am logged in as "alice"
When I log in as "bob"
Then I should be logged in as "alice"
When I try to log in as "bob" with a wrong password
Then the login should be refused with "Incorrect username and/or password."
Then I should not be logged in
When I log out
When I close the notices
```

## Rooms and messages

```gherkin
When I create the room "Weekly sync" with the topic "Plans for the week"
When I create the room "Team news" without encryption
When I open the room "Weekly sync"
Then I should be in the room "Weekly sync"
Then the room list should show the room "Weekly sync"
When I send the message "Hello from Alice"
Then the timeline should show the message "Hello from Alice"
When I leave the room "Weekly sync"
Then the room list should not show the room "Weekly sync"
```

## Invites and members

```gherkin
When I invite "bob" to the room
Then the member list should show "Bob"
Then the room list should show an invite to the room "Team news"
When I accept the invite to the room "Team news"
When I decline the invite to the room "Support"
```

## The room settings

```gherkin
When I open the room settings
When I set the room topic to "Dates and owners"
Then the room settings should show the topic "Dates and owners"
When I open the "Security & Privacy" tab of the room settings
Then the room access should be "Invite only"
When I close the room settings
```

## Traps found on a real site

- Each sign-in is a new device. The second sign-in of an account asks to confirm its identity; the sign-in steps reset
  it with the password, as a person with no other device does.
- A message of an encrypted room sent before a device signed in does not show its text on that device: read another
  account's message, or your own after signing in again, in a room made `without encryption`.
- Notices at the foot of the room list (backing up chats, notifications, a browser notice) cover its last entries; the
  pack's steps close them first, and `When I close the notices` does it before a built-in step.
- The timeline groups changes of the room (its creation, a topic change) into summaries: check a topic in the room
  settings, not in the timeline.
- A suite leaves every room it makes and answers every invite it sends: compare
  `bash cmd-tools-element-cli.sh <site> --counts` before and after.

## The book

For any automated functional testing in this work (a Gherkin feature, a step definition, choosing a
step, a test run and its failures), read the book *Automated Functional Testing Recipes* first.

- **Where.** Use the first that exists: `.claude/automated-functional-testing-recipes/` in the project,
  `~/.claude/automated-functional-testing-recipes/` (installed by webship/webship-js-ai-agent,
  webship/webship-js-skills or webship/ai-agents), or
  https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes
- **How.** Its `README.md` first, then the chapter that matches the task (one file per chapter,
  named by its subject), not the single complete file.
- **Which wins.** The installed webship-js package and the step pack are the source of truth for
  step phrasing. When they differ from the book, follow them and say so.
- **For Element.** Start with `ch07-waiting-dynamic-content.md` (waiting on the app's own signals, never on the clock)
  and `ch10-authentication-authorization.md` (signing in as an account of the users registry).

## Examples

Four features that pass on a site built with `--install --add-users`, in `examples/`: `examples/session.feature`,
`examples/rooms.feature`, `examples/settings.feature`, `examples/invites.feature`.
