# OPrep — friend games audit (v0.3.5 → v0.3.6)

Director's report: *"in friend challenges both friends do not see the same question at the same time — questions come ahead/behind."*
Scope: every game/invite between friends — **challenges** (`challenges/`), **Coin Loot** incl. Fastest Finger (`loot/`, `lootInv/`), **साथ पढ़ें** (`togetherInv/`, `groups/*/together`).

## सार (हिंदी में, छोटा)
- **चुनौती** कभी "एक साथ" थी ही नहीं: भेजने वाला पहले अकेले खेलता था, दोस्त 48 घंटे में कभी भी। हर फ़ोन अपनी रफ़्तार (बारिश-खेल) और अपनी घड़ी से चलता था। → पूरा हटाकर **लाइव मैच** बनाया (सर्वर-समय, घड़ी-मिलान, दोनों के उत्तर से तय अगला प्रश्न)।
- **Coin Loot** लाइव था, पर हर फ़ोन की घड़ी "सवाल फ़ोन पर पहुँचने" के पल से चलती थी — धीमे नेटवर्क वाले का सवाल/घड़ी पीछे, Fastest Finger के विकल्प भी पीछे खुलते थे; host को अपना सवाल सबसे पहले दिखता था। → अब सब सर्वर-समय पर (सवाल q.at+1 s पर सब फ़ोन पर एक साथ, विकल्प q.at+3 s पर)।
- **साथ पढ़ें** खेल नहीं (घड़ी का मिलान ज़रूरी नहीं), पर न्योता 4 मिनट तक देर से दिखता था। → अब listener से तुरंत + ध्यान-popup।

---

## 1. Challenges (v0.3.3–0.3.5, `lib/cloud/challenge_*.dart`, `lib/screens/challenges.dart`, functions `challengeCreated/challengeUpdated`)

### 1a. Every place timing could diverge
| # | Where | What happened |
|---|---|---|
| T1 | `challengePerson → _playAndSend` | **Asynchronous by design.** Sender played the whole set alone *before* the challenge was even created (`ar` stored in the doc); the friend played it any time within 48 h. The two players were never on the same question at the same moment. |
| T2 | `playChallengeSet → openGamePractice / GamePractice.opener` | Each phone ran the arcade "rain" engines (falling speed, round size, power-ups off) at its own pace; nothing linked the two sessions. |
| T3 | `scoreChallenge(ChAnswer.ms, allottedMs)` | Answer time and speed bonus measured by the phone itself (game-local ms; pauses/backgrounding counted differently on each phone). No server reference at all. |
| T4 | `_Countdown` | 3-2-1 driven by a local 800 ms `Timer.periodic`. |
| T5 | `Challenge.expiredAt / openFor / ch_hours_left` | Expiry = server `at` + 48 h, but compared with the **phone clock** (`st.now`). A phone whose clock is off showed wrong "hours left", hid still-valid challenges or showed expired ones as open (the rules then refused). |
| T6 | `badgeCount` | Same phone-clock comparison for the badge. |
| T7 | `ChallengeService._awardWins` | Day cap counted by phone date (fine, but unrelated to server). |
| T8 | `PendingChallenge` (non-friend) | A challenge to a non-friend was parked **on the sender's phone for up to 7 days** and sent only when the friendship was accepted and the sender's app happened to be open — arbitrary delay. |

### 1b. Every place the receiver had to choose something
| # | Where | Choice |
|---|---|---|
| R1 | Inbox `ChallengeTile` | Find the challenge in a 3-section inbox, then "स्वीकार करें" (then the game) or "मना करें". |
| R2 | `rematch` / "बदला लें!" | To answer back, the receiver had to become a sender: pick a game/topic/level again and **play alone first**. |
| R3 | Non-friend challenge | Accept a friend request first (`fr_with_ch_in`), then find the challenge separately. |
| R4 | Notification tap | Opened the app home only — no deep link to the challenge. |

### 1c. UX confusions
- U1 "पहले आप खेलेंगे, फिर आपका दोस्त" — sender had to play before sending; most expected a live match.
- U2 Result came hours/days later ("नतीजा जल्दी आएगा") — no excitement, no "together" feeling.
- U3 Inbox with three sections + "खेलने के लिए N घंटे बचे हैं" + long rule paragraphs (`ch_inbox_sub`, `chl_rule`).
- U4 Fixed 10 questions; game picker texts ("प्रश्न-बारिश: किसी टॉपिक के 10 प्रश्न") mixed choice + explanation.
- U5 "3 open per direction" cap message (`ch_too_many`) confused students who did not know what "open" meant.
- U6 Push said "48 घंटे के अंदर खेलें" — no action button; app-closed users had to search for it.

### 1d. Fix (v0.3.6) — old async mode removed completely
- New `duel/{a}_{b}` live match (one per direction; resend only after the previous one ended/expired). Old `challenges/` docs are **no longer read** by the app (no crash possible); they are deleted with the account; the rules block stays only so old docs can still be read/deleted (and the 83 existing emulator tests pass).
- Sender chooses everything (friend → game → subject/topic → 10/20/30 → भेजें, last choice remembered); receiver: one tap.
- Invite lives 2 min (server time). Sender sees a 2:00 countdown; on expiry "आपका दोस्त अभी उपलब्ध नहीं है — फिर से भेजें".
- Start: server-authoritative `startAt` (Cloud Function `duelWritten` = server now + 4 s; if the function is not deployed / slow, a phone writes it and the **rules check it is server time +2…8 s and both players are present**).
- Clock sync (`clock_sync.dart`): NTP style — serverTimestamp write+ack+read, several samples, min round-trip wins; heartbeats add refining samples (with a plausibility guard). Monotonic local clock (Stopwatch), so a phone clock change mid-match cannot break timing.
- Lockstep schedule (`live_logic.dart`, pure): Q0 = startAt; each question 20 s; answer counted if its **server** time is within [Qi−0.3 s, Di+1.5 s]; Ei = later of both answers (or Di+1.5 s); Q(i+1) = Ei + 2.5 s (2 s reveal + 0.5 s sync buffer). Both phones compute it from the same server data; a fast player cannot run ahead.
- Same questions/same order/same option order on both phones, preloaded before 3-2-1 (MCQ ids + `displayPaper(att)`; math/grammar items stored in the doc). Receiver cannot accept if its app lacks the questions (old content pack) → clear message.
- Disconnect: heartbeat every 4 s; no sign for >15 s → the other writes `done/left` (rules verify the 15 s against server time) and wins; leaving mid-match = immediate loss.
- Scoring unchanged in spirit: +10 per correct, +0…5 speed (now measured in server time); win bonus +10 coins, max 3 wins/day, not in rank/level/leaderboard; no wagering.

## 2. Coin Loot (`coinloot_service.dart`, `screens/coinloot.dart`)

### 2a. Timing divergence
| # | Where | What happened |
|---|---|---|
| C1 | `qSeenAt` + `timeLeft()` | Every answer clock started when the question **arrived on that phone**. A phone with 600 ms more latency showed the question and the 20/30 s clock 600 ms later — while the rules enforce the window from server `q.at`. Slow phones could get "समय पूरा" rejections (`lt_too_late`) while their UI still showed time. |
| C2 | `fffWait()` | Fastest Finger options opened 3 s after *local arrival*; the host sees its own write instantly (latency compensation), so the host's options opened first → unfair "fastest finger". |
| C3 | `revealSeenAt` + `showReveal` | Reveal shown 2.5 s from local arrival; the host posted the next question on its own local timing → phones drifted further each question. |
| C4 | `_onPlayers` `serverOffset = after − _seenWrite` | Server offset taken from one heartbeat with no round-trip correction (error = whole one-way latency, re-estimated only every 40 s). |
| C5 | `_drive` reveal | "first answer *seen locally* + 1.2 s". |
| C6 | `view` | The poster's own question was visible immediately; others saw it later. |
| C7 | 60-s gone rule | Used `serverNow` from C4 (offset error). |

### 2b. Receiver choices (invites)
- Invite arrived as a phone notification / a line inside the Coin Loot screen (`lt_invite_line`); push tap opened app home. Receiver then: open Coin Loot → "जुड़ें" → confirm entry coins → choose team (4-player) → "तैयार". (Entry-coin confirmation and team/ready are part of Coin Loot rules and remain.)

### 2c. Fix (v0.3.6) — same sync engine, rules unchanged
- `ClockSyncService` (same engine as live match) — probe at room open + heartbeat samples (min RTT, plausibility guard).
- Question shown on **all** phones at server `q.at + 1 s` (except to the asking team in Q&A mode, who don't answer it); FFF options at `q.at + 3 s` (exactly the rule's window), answer clock from `q.at`; reveal for 2.5 s from server `closedAt`; host reveals from the first answer's **server** time + grace. A FFF tap within 200 ms of the window start is delayed so it never reaches the server early.
- Invites: in-app attention popup (avatar, mode, entry; "जुड़ें" opens Coin Loot with the code and the usual entry-coin confirmation); push tap now opens Coin Loot (`data.open = loot`).
- Tests updated for the new show-time (2 unit expectations, 2 screenshot tests).

## 3. साथ पढ़ें (`together_service.dart`)
- G1 Invites were polled every 4 min (`inboxEvery`) → up to 4 min before the friend saw it in-app; no popup. **Fixed:** listener on `togetherInv/{me}/list` → immediate; attention popup ("जुड़ें और पढ़ें" / "अभी नहीं" / ×).
- G2 Partner minutes are estimated from `friendStatus` heartbeats (every 4 min) — not a timed game, so no clock sync needed; unchanged.
- G3 Receiver chooses nothing (topic set by host) — already correct.

## 4. In-app attention popup (director, binding)
- Generic `lib/widgets/attention_popup.dart` (`AttentionQueue` / `AttentionHost` / `AttentionItem`): one popup at a time, priority queue, optional countdown, primary/secondary, × close, optional link; callbacks run after the popup closes. Not tied to challenges (ready for "new eligible job" popups).
- `lib/screens/invite_popups.dart` feeds it: live challenge (priority 30, 2:00 ring, "और N चैलेंज"), Coin Loot (20), together (10). × = later (invite stays on the page while valid); shown again on app resume/cold start (after splash/onboarding); none while in a match.

## 5. Remaining risks / not done
- **App-closed push with action** relies on a manifest receiver for the FCM data broadcast (`LiveInviteReceiver`, same broadcast Firebase's own receivers use). Must be verified on two real phones (incl. Xiaomi/Oppo battery savers that block background broadcasts for "force-stopped" apps — FCM itself is blocked there too).
- Clock-sync accuracy is bounded by network asymmetry (NTP physics): simulation worst case 231 ms with 400–800 ms jittery links; a phone with a constant, very asymmetric link (e.g. 50 ms up / 800 ms down every time) can exceed 300 ms. Heartbeat samples keep improving the estimate during a match.
- Questions for MCQ matches come from the sender's content pack (ids); a receiver on an older app version may miss them → accept is blocked with "ऐप अपडेट करें".
- Legacy `challenges` rules block kept (read/delete of old docs + existing tests). Suggest removing create/update in a later version.
- Kotlin changes not compiled here (no Gradle allowed in this session) — first build will tell.
