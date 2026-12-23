# Nooz — App Store Connect answer sheet

What App Store Connect asks for the iPhone and iPad app in `apple/`, answered from the code. Nothing here
has been entered or submitted. `.github/workflows/ios-release.yml` uploads a build to TestFlight once its
four secrets are set.

| | |
|---|---|
| Bundle id | `com.asoc.nooz`, and `com.asoc.nooz.widgets` for the widgets (`apple/Config/Identity.xcconfig`, `apple/project.yml`) |
| App Group | `group.com.asoc.nooz`: one small file the app leaves for its widgets. Xcode registers it when it signs |
| Version | `0.5.1`; the build number comes from the workflow run |
| Devices | iPhone and iPad, iOS 16 and later. The neutral rewrite needs iOS 26 and Apple Intelligence |
| Category | News. Second: Reference |
| Price | Free, with nothing to buy inside |
| Support address | `https://asystemofcells.com/nooz` |
| Privacy policy | `https://asystemofcells.com/nooz/privacy` (has to carry the text of `privacy-policy.md` first) |

## Words

**Name** (30 at most): `Nooz`. If that is taken: `Nooz: the news you chose`.

**Subtitle** (30 at most): `What flowed, what you read`

**Promotional text** (170 at most):

> A front page made only of sources you chose. The Loom shows what they sent beside what you read. No account, no adverts, no notifications, no server of ours.

**Keywords** (100 at most):

> rss,feed,reader,opml,atom,newspaper,offline,privacy,bias,sources,headlines,widget,dictionary

**Description**:

> Nooz makes a front page from the sources you choose, and from nothing else. There is no feed picked for you and nothing is ranked by what keeps people scrolling: stories come in order of time, and the page ends.
>
> THE LOOM
> See what your sources sent, topic by topic, beside what you opened. By day, by week or by month, it is drawn from your own reading, on your own device.
>
> THE LENS
> Switch it on and charged wording is underlined as you read: a "slammed", a "so-called", an intensifier doing too much work. Press a mark to see which list the word is on, silence it, or add words of your own. On devices with Apple Intelligence, Nooz can suggest a plainer sentence, made on the device and refused if it changes a number, a name or a "not".
>
> READING
> • 141 checked feeds to pick from by region, any feed or site by its address, or an OPML file
> • The whole article where the publisher allows it, in three typefaces, with white, paper and dark
> • Search through headlines and through the articles you have opened
> • Saved stories that stay, text and all, even when you drop their source
> • Offline: no request at all, with the newest stories kept to read if you like
> • On iPad, a front page in columns, and the list beside the story
> • Two widgets: the newest headlines, and today's Loom
>
> IF YOU WANT THEM
> A dictionary to download, for the meaning of any word you select. Today in History, a few dated lines from Wikipedia. Both are off until you ask.
>
> WHAT IT DOES NOT DO
> No account, no adverts, no analytics, no notifications, no streaks. We run no server for it.
>
> Nooz's own words are in 30 languages, some still partly in English.

**What's new**: `The first version for iPhone and iPad.`

## App privacy

**Data Not Collected.** Apple counts data as collected when it leaves the device and is kept by the developer
or a partner. Nooz has no server, no analytics, no advertising and no third-party code. Its requests go to the
publishers a reader chose, and, only once switched on or tapped, to Wikipedia (Today in History) and GitHub (the
dictionary). `apple/Nooz/PrivacyInfo.xcprivacy` says the same. **Tracking: no.**

Before submitting, open the archive in Xcode, choose Generate Privacy Report, and check that it agrees.

## The other questions

| Question | Answer |
|---|---|
| Third-party content? | **Yes**: feeds and pages of publishers the reader picks, as any feed reader shows. Whether you have the rights you need is yours to state |
| Export compliance | Only the system's own HTTPS, so exempt. `ITSAppUsesNonExemptEncryption` is already `false` |
| Advertising identifier | Not used |
| Sign-in needed for review | No, there are no accounts |
| Age rating | Parental controls, age checks, chat, user content, advertising: none. Unrestricted web access: **No**, links open in the reader's browser. News can describe violence and other hard things, so answer "infrequent" rather than "none" for realistic violence and mature themes |
| Trader status in the EU | Yours to declare |
| Licence | Apple's standard one, unless you give another. The source is under PolyForm Noncommercial |
| China mainland | News apps need a permit there. Leave it out |

## Notes for the reviewer

> Nooz is a feed reader. It publishes nothing of its own: it shows the feeds that the person adds, as RSS and Atom readers do, and links every story to its publisher.
>
> No sign-in is needed. On first opening, tap "Start with five sources", or "Choose your sources" to pick from the list or type an address.
>
> The lens is the eye in an article's toolbar. It is a fixed list of words, shown in full under Settings, Loaded-language word list, and every mark says which list it is from. "Suggest a neutral rewrite" appears only where Apple's on-device model is available, runs through the Foundation Models framework, and is shown beside the original, never in place of it.
>
> There are no notifications, no purchases and no background activity.

## Pictures

A 6.9-inch iPhone and a 13-inch iPad are the two required sizes. Take them on a simulator or a device with real
sources: the front page, an article with the lens on, the Loom, Contrast, the front page in the dark.

## In order

1. Join the Apple Developer Program. Accept its agreements in App Store Connect.
2. App Store Connect, Users and Access, Integrations: make a key with the App Manager role. It is shown once.
3. In this repository's Settings, Environments: make `app-store`, add yourself as required reviewer, and set
   `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_API_KEY_P8`.
4. App Store Connect, Apps: a new iOS app with the bundle id above.
5. Actions, iOS release (TestFlight), Run workflow. The button is there once this is on the default branch.
6. Go through `native/DEVICE_CHECKS.md` on a real iPhone and iPad before anything is submitted.
