# Fikr — Quran Before Scroll

**Pause with the Quran before you scroll.** A Muslim screen-time app that blocks distracting apps (Instagram, TikTok, YouTube…) until you read and reflect on today's Quran verses. Inspired by the BibleScroll concept, built for Muslims, with a focus on understanding, privacy and respectful design.

## Docs
| Doc | What's inside |
|---|---|
| [docs/01-RESEARCH-BIBLESCROLL.md](docs/01-RESEARCH-BIBLESCROLL.md) | How BibleScroll works, pricing, ratings, revenue, growth, complaints |
| [docs/02-RESEARCH-MUSLIM-MARKET.md](docs/02-RESEARCH-MUSLIM-MARKET.md) | 30+ Muslim competitors, expected reception, religious concerns, market size, Quran content licensing |
| [docs/03-EXECUTION-PLAN.md](docs/03-EXECUTION-PLAN.md) | Positioning, MVP, architecture, pricing, timeline to Ramadan 2027, go-to-market, KPIs, risks |

## Structure
```
ios/        Swift + SwiftUI app with Screen Time extensions — see ios/README.md (in progress)
android/    Kotlin + Jetpack Compose app
backend/    Fikr API: Cloudflare Worker that keeps the Quran Foundation secret off the phone (see backend/README.md)
content/    Quran text (Tanzil) + licensed translations
docs/       Research and plans
```

## Content attribution
Quran text: Tanzil Project (tanzil.net), CC BY 3.0. Translation/audio data: Quran Foundation (quran.foundation).
