# Research: Muslim market, competitors, reception & licensing

> Researched 27 Nov 2026 from search results and tracker summaries (store pages could not be opened directly). **[U]** = unverified.

## 1. ⚠️ The headline: this category already exists and is crowded
Since 2025, **30+ Muslim apps** lock your phone until you read Quran, pray, or do dhikr. Most are small, iOS-only, indie, months old. Being first is impossible — **winning on quality, trust, Android and brand is still very possible**, because no one has broken out yet.

### Direct competitors (Quran-reading gate)
| App | Platform | Traction | Price | Notes |
|---|---|---|---|---|
| **Quran Unlock** | iOS + Android | iOS 4.7★ (223), Play 4.9★ (~3.4K), 100K+ installs | $4.99/wk → $99.99 lifetime [U] | Market leader; only ~$655 MRR, listed for sale at $9K [U] |
| Nur | Android | – | – | Daily goal in pages/minutes/juz |
| QuranLock | iOS | – | – | Unlock per verses read |
| Quran Unlock – Falah | iOS | – | – | Daily goal + full mushaf |
| Khatm | iOS | – | Free | Verse each time a blocked app opens |
| Ayah First | iOS | – | – | Daily ayah + translation + summary |
| Quran Gate | iOS | – | Freemium | Heavy SEO content |
| Quran Time | iOS | – | $0.99/mo–$4.99/mo [U] | |
| Quran Screen | iOS + Android | – | Premium only | Unlocks after 30 s **voice recitation** |
| Quran Mode, Niyyah, NoorLock, DeenUnlock, QuranScroll, Iqra… | mostly iOS | few ratings | freemium | Long tail |

### Adjacent: prayer locks & "earn time with worship"
PrayLock, Salah Lock, FivePrayer, Aqimo, prayd, 5Locks, Qif, Prayer Pause, Noor Focus, **Nafs** ($4.99/mo, $29.99/yr, $79.99 lifetime — 1 min worship = 1 min screen), DuaLock, Deen Guard.

### Big Muslim apps (none has app-blocking — yet)
| App | Scale | Model |
|---|---|---|
| Muslim Pro | 170M+ downloads (claim) | Ads + Premium $34.99/yr |
| Quran.com / Quran Foundation | 82–95M yearly actives | Free, donation-funded charity |
| Tarteel AI | millions | Premium ~$7.50/mo |
| Athan Pro, Quran Majeed | 100s of K iOS ratings | Freemium + ads |
| Pillars | 1.6M users (claim) | Ad-free, privacy-first |
| Quranly | habit tracker w/ streaks | ~$5.99/mo |

**Threat:** if Muslim Pro or Tarteel ship an app-lock feature, small players get squeezed. Speed and brand matter.

## 2. How Muslims are likely to receive it (reputation forecast)
**Positive (likely majority):**
- Strong, genuine pain: phone addiction, missed Fajr, doomscrolling; screen-time reduction framed as *muhasabah* (self-accounting) resonates.
- Christian analogs average **4.7–4.9★** — people who install a friction app are self-selected and grateful.
- Ramadan creates a yearly surge of motivation to build Quran habits.

**Negative / risks to design around:**
| Concern | What people will say | Our answer |
|---|---|---|
| Paywall bait | "Ad said free, then paywall" (real review on a competitor) | Genuinely useful free tier; honest ads |
| Price | "Should be free, it's Quran" — common Muslim-app expectation; $60/yr criticised | Low price, lifetime option, "sponsor a user" sadaqah model |
| Privacy | Muslim Pro 2020 location-data scandal still cited | No ad/tracking SDKs, "Data Not Collected" label, on-device only |
| Sincerity (ikhlas) | "Reading Quran to unlock Instagram is transactional" | Frame as a *pause/reminder*, set niyyah, never "earn your scroll" |
| Quran as a chore | Associating the Quran with frustration | Short gentle gates, reflection, emergency skip |
| Reading without understanding | Timers ≠ understanding | Arabic + translation + 1-line reflection/tafsir + optional comprehension tap |
| Adab | Verses shown in disrespectful contexts; wudu; menstruation | Optional wudu reminder; dhikr/dua alternative mode; respectful UI |
| Gamification | Streaks/"hasanat counters" become the goal | Gentle streaks with freeze, **no claims of calculating reward** |
| Bypass | Easy to disable, esp. Android | Screen Time passcode guide (iOS); strict-mode on Android |

No scholarly fatwa specifically on Quran-gated blockers was found — **getting a scholar review/endorsement is a differentiator.**

Rulings on reading from phones (for the adab section): IslamQA #106961 permits reading/touching a phone without wudu (it's not a mushaf); some Hanafi opinions say don't touch the screen text without wudu; wudu is recommended (SeekersGuidance).

## 3. Market size
- ~2.0 billion Muslims, 25.6% of the world, fastest-growing religion (Pew, 2025); young, mobile-first.
- Muslim media & recreation spending $276B (2024, DinarStandard SGIE).
- **Ramadan 2027 ≈ 8 Feb – 9 Mar 2027.** Downloads spike from late Sha'ban. This is our launch window.

## 4. Quran content & licensing (important!)
| Source | Use | License |
|---|---|---|
| **Tanzil.net** Arabic text | Bundle offline | CC BY 3.0, verbatim only, credit Tanzil + link ✅ |
| **Quran Foundation API** (Quran.com) | Translations, tafsir, audio | Paid apps allowed; OAuth2 client credentials (needs small backend); attribution required; **1-week cache limit** unless Content Sync ✅ |
| Sahih International | Popular English translation | Copyrighted — only via QF API or written permission ⚠️ |
| The Clear Quran | Modern English | All rights reserved — via QF API or Al-Furqaan permission ⚠️ |
| Yusuf Ali (1934), Pickthall (1930) | Offline fallback | Generally public domain (verify per country) |
| everyayah.com audio | Recitation | **No commercial license** — avoid; use QF audio ❌ |

## 5. Platform feasibility
- **iOS:** Apple Screen Time APIs (FamilyControls, ManagedSettings, DeviceActivity). Requires the **Family Controls (Distribution) entitlement** request to Apple — apply on day 1, it can take weeks.
- **Android:** UsageStatsManager + overlay is the safer Play-policy route; AccessibilityService needs a Play declaration and is often rejected. Android blocking is weaker but **most competitors ignore Android → opportunity** (huge Android share in Muslim-majority countries).

## Sources
- https://apps.apple.com/us/app/quran-unlock/id6754449406 · https://play.google.com/store/apps/details?id=com.app.quranunlock · https://trustmrr.com/startup/quran-unlock
- https://qurangate.app/blog/muslim-app-blocker · https://www.getnafs.com/blog/best-islamic-screen-time-apps-2026/ · https://niyatapp.com/articles/apps-that-block-your-phone-until-you-pray
- https://www.vice.com/en/article/muslim-apps-location-data-military-xmode · https://www.aljazeera.com/news/2020/11/17/report-us-military-buying-location-data-on-popular-muslim-apps
- https://quran.foundation/ · https://tarteel.ai/pricing · https://thepillarsapp.com/
- https://islamqa.info/en/answers/106961 · https://seekersguidance.org/answers/hanafi-fiqh/is-it-permissible-to-read-the-quran-on-a-screen-without-wudu/
- https://www.pewresearch.org/short-reads/2025/06/10/islam-was-the-worlds-fastest-growing-religion-from-2010-to-2020/ · https://www.dinarstandard.com/insights/sgier-2024-25
- https://api-docs.quran.foundation/legal/developer-terms/ · https://tanzil.net/docs/tanzil_project · https://github.com/quran/quran_android/issues/434
- https://support.google.com/googleplay/android-developer/answer/10964491
