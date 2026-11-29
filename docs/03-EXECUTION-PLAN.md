# Execution Plan — "Fikr"

*Fikr* (فكر) = reflection — "afala tatafakkarun", will you not reflect? Store title: "Fikr: Quran Before Scroll". (Renamed from the working name "Fikr", which is already used by several App Store apps.) Run a formal trademark check before launch.

## 1. Positioning
> **"Pause with the Quran before you scroll."**
> The Quran app-blocker that helps you *understand*, respects your privacy, and works on iOS **and** Android.

Why we can win in a crowded field (see `02-RESEARCH-MUSLIM-MARKET.md`):
1. **Understanding over timers** — Arabic + translation + one-line reflection + optional "what did this ayah say?" tap. Competitors mostly time or count.
2. **Trust** — no ad/tracking SDKs, "Data Not Collected" privacy label, scholar-reviewed adab. A direct answer to the Muslim Pro scandal.
3. **Android done properly** — most rivals are iOS-only.
4. **Fair pricing** — real free tier + lifetime + "sponsor a sibling" sadaqah plan.
5. **Respectful design** — niyyah prompt, wudu reminder, dhikr/dua mode for days one can't recite, streak freezes.

## 2. MVP scope (v1.0, iOS)
| Must have | Later (v1.1+) |
|---|---|
| Onboarding: goals, niyyah, Screen Time permission, pick apps | Prayer-time locks (lock at each salah) |
| Daily gate: apps shielded until today's portion is read | Voice recitation check (Tarteel-style) |
| Reader: Arabic (Tanzil) + translation + transliteration toggle | Khatm (full Quran) plans, juz tracking |
| Read-detection: time counts only while reader is foreground + scroll through all ayat | Friends/family circles, shared khatm |
| 1-line reflection + optional comprehension tap | Ramadan mode (larger goals, iftar countdown) |
| Audio recitation per ayah (QF API) | Tafsir snippets (Ibn Kathir summary via QF) |
| Custom shield screen with an ayah | Android app (v1.5) |
| Emergency unlock (limited, with reason) | Widgets, Apple Watch |
| Dhikr/dua alternative mode | More languages: Arabic UI, Urdu, Indonesian, Turkish, French, Bengali, Malay |
| Streak + freeze, gentle stats | |
| Paywall (RevenueCat), 7-day trial | |
| Languages: English UI; translations EN + 1–2 more | |

## 3. Tech architecture
**iOS (first):** Swift + SwiftUI, iOS 16+ (ideally 17+).
- `FamilyControls` — authorization + `FamilyActivityPicker` for choosing apps.
- `ManagedSettings` — apply/remove shields.
- `DeviceActivity` monitor extension — reset the daily shield at midnight / prayer times.
- `ShieldConfiguration` extension — custom shield showing an ayah + "Open Fikr" button.
- `ShieldAction` extension — handles shield button taps.
- App Group shared storage between app and extensions.
- Offline Quran text bundled (Tanzil), translations/audio from QF API with caching within their terms.

**Android (second):** Kotlin + Jetpack Compose.
- `UsageStatsManager` + foreground service to detect blocked apps; `SYSTEM_ALERT_WINDOW` overlay to show the gate.
- Avoid AccessibilityService unless Play declaration is approved.
- Shared content layer (same JSON content bundle as iOS).

**Backend (tiny):** Cloudflare Workers (or Supabase edge function).
- Token proxy for Quran Foundation API (client secret must stay server-side).
- Daily verse/portion config, feature flags. **No user accounts in v1**; nothing personal stored.

**Services:** RevenueCat (subscriptions), TelemetryDeck or self-hosted privacy-preserving analytics (no IDFA), Sentry for crashes.

**Why native, not Flutter/React Native:** Screen Time APIs require native app extensions on iOS and native services on Android; cross-platform frameworks add friction exactly where the core feature lives. Shared logic is small (content JSON).

## 4. Monetization
| Plan | Price (US; regional pricing lower) |
|---|---|
| Free | 1 blocked app, 1 daily gate, Arabic + 1 translation |
| Premium monthly | $4.99 |
| Premium yearly | $29.99 (7-day free trial) |
| Lifetime | $79.99 |
| "Sponsor a sibling" | Buy a year for a student who can't afford it (sadaqah) |
| Family | $49.99/yr, up to 5 |

No weekly plan (BibleScroll's $9.99/week draws "deceitful payment" complaints). Use **purchasing-power-parity pricing**: Pakistan, Indonesia, Egypt, Bangladesh, Nigeria need far lower prices.

## 5. Timeline — aim for Ramadan 2027 (≈ 8 Feb 2027)
Today is 27 Nov 2026 → ~10 weeks. Tight but feasible for an iOS MVP with a dedicated team.

| Week | Dates | Milestones |
|---|---|---|
| 0 | 27 Nov – 3 Dec | Apple Developer account; **request Family Controls Distribution entitlement**; register QF API client; name + trademark check; brand/logo; RevenueCat |
| 1–2 | 4 – 17 Dec | Screen Time POC (pick apps → shield → unlock); content pipeline (Tanzil + QF); design system in Figma |
| 3–4 | 18 – 31 Dec | Reader, read-detection, reflection, audio; onboarding flow; custom shield |
| 5–6 | 1 – 14 Jan | Paywall, streaks, dhikr mode, emergency unlock; scholar review of content & adab; landing page + waitlist |
| 7 | 15 – 21 Jan | TestFlight beta with 100–300 users (masjid groups, MSA chapters, waitlist); bug fixing |
| 8 | 22 – 28 Jan | **Submit to App Store** (leave 1–2 weeks for review/rejections) |
| 9–10 | 29 Jan – 8 Feb | Launch in late Sha'ban; creator campaign; Ramadan ads begin |
| Ramadan | 8 Feb – 9 Mar | Ramadan mode, daily content, push to khatm; measure retention |
| Post-Ramadan | Mar – Jun 2027 | Android launch, prayer-time locks, languages, Eid/Shawwal retention |

**Fallback:** if the Family Controls entitlement is delayed, launch on Android first in Ramadan and iOS when approved.

## 6. Go-to-market
1. **Pre-launch waitlist** (landing page + "Ramadan challenge" sign-up).
2. **Muslim creators** on TikTok/Reels/YouTube Shorts (lifestyle, deen, productivity) — 60-90s "I blocked Instagram until I read Quran for 30 days" videos. This is how "Scroll The Bible" went viral.
3. **Paid Meta + TikTok ads** — BibleScroll's main engine (300+ concurrent Meta ads). Start testing in January with small budgets, scale what converts in Ramadan.
4. **Community:** masjids, MSAs (university Muslim student associations), Islamic schools, halaqas — free codes for students.
5. **Scholar/imam endorsement** — credibility no competitor has.
6. **ASO:** keywords "Quran", "screen time", "app blocker", "Ramadan", "Muslim focus"; localized listings for Indonesia, Malaysia, Turkey, Pakistan, Gulf, UK, US, France.
7. **PR:** Muslim media (Muslim Ink, 5Pillars, Al Jazeera tech, Salaam Gateway), "privacy-first Muslim app" angle.

## 7. Team & budget (lean estimate)
| Role | Notes |
|---|---|
| iOS engineer (Swift, Screen Time experience) | critical path |
| Android engineer | from Feb |
| Product designer | onboarding + paywall matter most |
| Content/religious advisor | scholar review, translations, reflections |
| Growth marketer | creators + paid ads |

Rough budget for MVP + Ramadan launch: dev & design $15–40K (agency/freelance) or founders' time; ad test budget $5–20K for Ramadan; creator seeding $3–10K; tools ~$100/mo. (Estimates — adjust to your situation.)

## 8. KPIs
- Onboarding completion → permission granted ≥ 60%
- Trial start ≥ 25% of installs; trial → paid ≥ 35%
- D7 retention ≥ 40%, D30 ≥ 20%
- Daily gate completed on ≥ 70% of active days
- App Store rating ≥ 4.7★
- Average reported screen-time reduction (self-reported, on-device)

## 9. Risks
| Risk | Mitigation |
|---|---|
| Apple entitlement delay | Apply week 0; Android fallback |
| Screen Time API bugs (shields stuck) | Defensive code, "repair shields" button, test on many iOS versions |
| Crowded market / Muslim Pro adds feature | Move fast to Ramadan; brand + trust + Android + scholars |
| Content licensing | Tanzil + QF API only; written permissions for any bundled translation |
| Religious criticism | Scholar review, niyyah framing, no reward claims, respectful copy |
| Low willingness to pay | Strong free tier, PPP pricing, lifetime, sadaqah sponsorship |
| Paywall-bait reputation | Honest ads, clear trial reminders, easy cancellation |

## 10. Immediate next steps (this week)
1. Confirm the final name; buy domain.
2. Open Apple Developer + Google Play accounts (organisation account recommended).
3. Request Family Controls distribution entitlement.
4. Register Quran Foundation API client.
5. Start the iOS Screen Time proof-of-concept in this repo.
