# OPrep — Firebase (Phase 1, v0.3.0 · community v0.3.1: Coin Loot + सवाल-जवाब)

Project `oprep-c9bea` · **Spark (free) plan** · Google sign-in only · Firestore `(default)` in
**asia-south1 (Mumbai)** · no Realtime Database, no Cloud Functions, no Storage, **no Analytics,
no Crashlytics, no ads SDKs**.

**v0.5.2 (director, 19 Dec 2026): Google login is now MANDATORY.** The first screen is `LoginGate`
(`lib/screens/login_gate.dart`, mounted in `OPrepApp.builder` while `CloudService.gateOpen` is false) — no skip.
One account = Firebase uid, the same in the Play build (`in.oprep.app`) and the Direct APK
(`in.alfaacademy.oprep.direct`); logging in restores everything from `users/{uid}/progress/*` (profile, exam,
settings, coins, study time, answers, arcade, essentials) and a returning student skips onboarding.
An account that is already signed in keeps working offline; only a *new* login needs internet.
Merge rule on login/backup (`decideRestoreKey`, `sync_logic.dart`): empty/new phone → the account wins for every key;
running phone → per key the side with more progress (`progressScore`) wins, else the newer `mtime`.
An empty (not yet onboarded) phone never uploads its files. Auto-backup: when something changed, on app pause
(≥15 min since last) and every 30 min while open; every backup first pulls anything better from the account.
Log-out (`signOut(wipe: true)`) backs up first (refused if offline) and then wipes this phone.
Under-16 cannot continue past the onboarding details step (`ob_under13`). Account + data deletion: Settings → `DeleteAccountScreen`.
Not tied to the account yet (open questions): Direct-APK premium unlock code (`premium_exp`, bound to the device app-ID),
AI-teacher recharge/quota (server keyed by app-ID), Physical-test data (excluded from backup by privacy promise),
AI-teacher character/sound prefs, one-liner text size, `Premium` code.

Before v0.5.2 login was optional: without a login (or with no network, or if Firebase
fails to start) everything except leaderboard / groups / friends / Coin Loot / Q&A / backup worked as before.

| Thing | Where |
|---|---|
| Security rules (paste into console) | `/home/claude/oprep/firebase/firestore.rules` |
| Rules tests (emulator) | `/home/claude/oprep/firebase/tests/rules.test.mjs` (Phase 1) + `tests/coinloot_qa.test.mjs` (v0.3.1) + `tests/friends_together.test.mjs` (v0.3.2: friends, together, public profile streak/badges, username change) |
| App code | `lib/cloud/` (`doc_store.dart`, `firebase_store.dart`, `sync_logic.dart`, `cloud_service.dart`), UI in `lib/screens/cloud_ui.dart` |
| Coin Loot | logic `lib/cloud/coinloot_logic.dart`, Firestore `lib/cloud/coinloot_service.dart`, UI `lib/screens/coinloot.dart` |
| सवाल-जवाब (Q&A) | logic `lib/cloud/qa_logic.dart`, Firestore `lib/cloud/qa_service.dart`, UI `lib/screens/qa.dart` |
| Budget constants | `CloudBudget` (`sync_logic.dart`), `LootRules` (`coinloot_logic.dart`), `QaRules` (`qa_logic.dart`) |

## 1. Privacy promises → how the app keeps them

| Promise (OPrep-Legal-Pages-v1) | Implementation |
|---|---|
| No analytics / ads | Only `firebase_core`, `firebase_auth`, `cloud_firestore`, `google_sign_in`. The APK has no `firebase-analytics` / `measurement` classes (checked on the release build). |
| Data in India | Firestore location asia-south1 (set when the database was created). |
| Running route never uploaded | `oprep_physical_v2` is **excluded** from backup (`Store.backupKeys`); no doc holds GPS data. |
| Others see only username, photo (avatar), exam, level, coins/rank, district, state, achievements | Public doc `users/{uid}` and board entries allow **only** those keys (rules `hasOnly`). |
| Email, DOB, category, height, weight, phone, **mock scores** never shown | DOB/category/height/weight live in `users/{uid}/private/profile` (owner-only). Email is never written to Firestore (it stays in Firebase Auth). Mock scores are **not** on any board (see §6). |
| App is for ages 16+ (`minAppAge`); 16–17 parental consent | `signIn()` refuses under-16 (`cl_under13`, key name kept); under-18 without the onboarding consent refuses (`cl_need_consent`). `private/profile` records `consentAt` + `consentBy: "self-declared"`. |
| Deletion within 30 days | In-app delete is **immediate** (§8). The web page link is shown for people who cannot open the app. |
| Q&A posts/photos (v0.3.1) | Visible only to **logged-in** students (rules `signedIn()`); report on every post/answer, **auto-hidden after 3 reports**; phone numbers/emails/links/abuse masked on the phone before sending; **no direct messages**. Privacy-page lines needed — see §13.6. |
| Coins never money | Coin Loot uses only coins earned by studying; nothing is bought, nothing is paid out as money/prizes; winnings never count for rank/level/leaderboard (§12). |

## 2. Data model

```
usernames/{name}                     { uid }                         unique handle, ^[a-z0-9_]{3,20}$
users/{uid}                          PUBLIC (any signed-in user can read)
  username, district?, state?, exams?[≤6], level?, equipped?[≤12], achievements?[≤30], streak?(0–5000),
  earnedCoins, dayCoins, dayStart(ts), coinsAt(ts), updatedAt(ts)
users/{uid}/private/profile          OWNER ONLY
  dob, gender, category, domicile, education, heightCm, chestCm, weightKg, exams, level,
  consentAt?, consentBy?("self-declared"), updatedAt
users/{uid}/private/meta             OWNER ONLY  { boards:[ids], groups:[ids] }  (used for deletion)
users/{uid}/progress/meta            OWNER ONLY  { n, at, keys... }   backup header
users/{uid}/progress/c{i}            OWNER ONLY  { i, d }             backup chunk (≤300 000 chars)

boards/{exam}_{YYYY-Www}/entries/{uid}   weekly board (IST ISO week)
boards/{exam}_all/entries/{uid}          overall board
  username, district?, level?, equipped?, coins, studyMin, at(ts)        — no mock score

presence/{uid}                       { lastActive(ts), studying, exam }   "studying now"
friendStatus/{uid}                   { subj, subjE, studying, todayMin, day, streak, tg, tgMin, lastActive }  (v0.3.2) mutual friends only
togetherInv/{uid}/list/{gid}         { from, name, topic, topicId, exam, exp, at }   (v0.3.2) "study together" invite
groups/{gid}/together/s              { host, guest, topic, topicId, exam, state invited|live|done, at, liveAt, endAt } (v0.3.2)

groups/{gid}                         { name, host, exam, members[≤10], topic?, code, createdAt, lastJoinCode? }
groups/{gid}/members/{uid}           { joinedAt, lastMessageAt }          per-member chat rate limit
groups/{gid}/messages/{mid}          { uid, name, text(1..300), at }
groupCodes/{CODE}                    { gid, host }                        join-by-code lookup (get only)

friends/{uid}/list/{other}           { status: out|in|ok, username, at }  mutual acceptance
reports/{id}                         { reporter, kind, target, gid?, mid?, text≤500, at }  create-only
                                     (v0.3.1 kinds: message · loot · qa_q · qa_a)

# ---- v0.3.1 Coin Loot (§12) — every doc carries exp (TTL)
lootCodes/{CODE}                     { rid, host, exp }                    join-by-code lookup (get only)
loot/{rid}                           room: host, code, mode(qa|fff), size(2|4), entry(20|40|80), nq, exam, subj, sname,
                                     players[≤size] (seat order), pot (= entry × players), state(lobby|live|done),
                                     createdAt, startAt?, exp, pay?{uid:int}, endAt?, why?(end|left|cancel), gone?
loot/{rid}/lootP/{uid}               { name, team(A|B), paid(= entry), ready, seen(server time), exp }
loot/{rid}/lootQ/{i}                 { by, team(A|B|H), h = sha256("rid:i:k:salt"), t (question text/options — no answer,
                                       no explanation), ref{e,id,p(option order)}, at, exp }  → later + { k, salt, closedAt }
loot/{rid}/lootA/{i}_{uid}           { uid, i, c, at(server time), exp }   one per player per question, create-only
lootInv/{uid}/list/{rid}             { from, name, code, mode, entry, exp, at }   invite (friends only)

# ---- v0.3.1 सवाल-जवाब / Q&A (§13)
qaUser/{uid}                         OWNER ONLY { dayStart, qN, aN, iN, lastQ, lastA, lastI, acc(0..100), att, aq[], bl[] }
qa/{qid}                             { uid, name, exam, subj, text(5..600), img(bool), at, ans, ok, okBy?, reports, hidden }
                                     qid = (9999999999999 − ms) + 4 chars → document-id order = newest first
qa/{qid}/img/0                       { b: bytes ≤150 KB JPEG, uid, at, exp(+120 d) }   loaded only on tap
qa/{qid}/rep/{reporter}              { at, why }                           one report per student
qa/{qid}/ans/{uid}                   { uid, name, text(2..800), at, votes, ok, byAsker, reports, hidden }  one answer per student
qa/{qid}/ans/{uid}/v/{voter}         { at }                                one "correct" per eligible student
qa/{qid}/ans/{uid}/rep/{reporter}    { at, why }
```

No composite indexes are needed: every query is a single-field `orderBy`/range
(`entries` by `coins`, `presence` by `lastActive`, `messages` by `at`, `groups` `members array-contains`).
v0.3.1 adds only **equality-only** queries (Q&A list: `exam ==`, `hidden ==`, optional `subj ==`, no `orderBy` —
Firestore merges single-field indexes; newest-first comes from the document id) and plain sub-collection reads
(`lootP`/`lootQ`/`lootA`, `ans where hidden == false`). `firestore.indexes.json` stays empty.

## 3. Leaderboards and IST weeks

* Week key = ISO week of the **IST** calendar date (`weekKeyIST`), Monday 00:00 IST → Sunday 23:59 IST.
* A week becomes **final on the following Monday 18:00 IST** (`weekFinalAt`). Until then the app
  still pushes late coins earned in that week (offline catch-up); after that the entry is frozen
  by the client, and "last week's rank" is cached once.
* Rank = `count()` of entries with more coins + 1 (one aggregation read, not a full scan).
* ↑/↓ on "My rank" compares with the rank last seen (stored locally in `oprep_cloud_v1`).
* Weekly coins come from `rankByDay` (bonus 2× coins are excluded, so purchases can't buy rank).
* Home shows top 3 (60-min cache); समुदाय → लीडरबोर्ड shows top 15 (30-min cache; manual refresh at most once a minute).

## 4. Anti-cheat — honest limits (no Cloud Functions on Spark)

The server cannot recompute coins, so the rules **bound** what a client may claim:

| Limit | Value |
|---|---|
| Coins only go up; ≥ 60 s between increases | per doc (`coinsAt`/`at` = server time) |
| Rate | Δ ≤ 30 × minutes-since-last + 200, and Δ ≤ 500 per write |
| Daily | `dayCoins` ≤ 3 000; new day only ≥ 24 h after the server-time `dayStart` |
| First upload of old progress | ≤ 30 000 overall, ≤ 3 000 on a weekly board |
| Weekly board ceiling | 21 000 |
| Study minutes on boards | Δ ≤ minutes-since-last + 5 |

The client clamps its pushes to these limits and catches up over several syncs.
**What this does not stop:** a modified app can still claim up to these caps (≈3 000 coins/day)
without studying. That is a fair-play bound, not proof. If cheating appears, Phase 2 (Blaze +
Functions or App Check) is the fix; reports (`reports/`) give the signal.

## 5. Groups, chat, friends

* Max 10 members (rules). Host can rename, add/remove, transfer host; any member can leave; when
  the host leaves, hosting passes to the next member (or the group is deleted if empty).
* Invite by username (host adds) or by 6-character code (`groupCodes/{CODE}`; the joiner may add
  only themselves and must quote the code — rules verify it).
* Chat: text 1–300 chars, **1 message per 2 minutes per member** enforced by rules via
  `members/{uid}.lastMessageAt == request.time` in the same batch. Phone numbers, emails and links
  are masked with `•`, a small abuse list with `*` (client-side, `maskMessage`). Long-press → Report.
  Voice notes are shown as "जल्द" (needs Storage → not on Spark).
* Members sheet shows an online dot if that member's presence is within 6 minutes.
* Friends: request → the other side accepts → both have `status: ok`. Either side can remove (both docs).

## 6. Deviation from the brief: no mock score on leaderboards

The brief listed mock score on board entries, but the published privacy page says mock scores are
**never shown to others**. Rules reject any extra key on entries, and the client never sends it.
Boards rank by coins (+ study minutes shown to self). Changing this needs the privacy page changed first.

## 7. "Studying now" (presence)

Written **only while the study timer is actually counting**, every 4 minutes
(`presence/{uid}.lastActive = request.time`; rules require ≥ 30 s between writes). Count =
`count()` of `lastActive > now − 6 min`, cached 5 minutes. (The brief suggested a tighter cadence;
4 min / 6 min keeps writes inside the free tier — see §9.)

## 8. Backup / restore and account deletion

* **Auto backup** on app pause at most once per 20 h; manual "Backup now" in Settings.
  Every local key carries an mtime (`oprep_mtime_v1`); on first login / restore the newer side wins
  per key (local wins on a tie; empty local → download).
* **Delete** (Settings → "खाता और डेटा मिटाएँ"), in this order:
  1. every message I wrote in each of my groups → anonymised (`uid:"deleted"`, `name:""`, shown as "हटाया गया उपयोगकर्ता");
  2. leave every group (host passes on / empty group deleted, its code doc removed);
  3. friend links on both sides;
  3b. (v0.3.1) सवाल-जवाब: my questions and answers → anonymised (`uid:"deleted"`, `name:""`, text stays — same as chat),
      my photos (`img/0`) **deleted**, `qaUser` deleted; Coin Loot invites to me deleted. My "correct" votes and report
      markers keep only an opaque doc id (the old uid, no profile behind it) so nobody can vote twice; Coin Loot rooms
      expire by themselves (§12.6);
  4. board entries (all boards in `private/meta`), presence, backup chunks, private docs, public doc, username;
  5. Firebase Auth user (re-authenticates with Google if Firebase asks for a recent login);
  6. all local data on the phone.
  The whole sequence is tested in `rules.test.mjs` (emulator) and `cloud_test.dart` (in-memory).

## 9. Free-tier budget (Spark: 50 000 reads, 20 000 writes, 20 000 deletes per day)

Per **engaged** student per day (≈45 min counted study, 3 app opens, opens the full board twice,
one group chat, sends 3 messages):

| | Reads | Writes |
|---|---|---|
| Start-up (own doc, meta, 3 board entries; once per process) | ~11 | — |
| Home leaderboard (top 3 + rank count, 60-min cache) | ~12 | — |
| Full leaderboard ×2 (top 15 + count) | ~32 | — |
| "Studying now" count (5-min cache) | ~4 | — |
| Presence (4-min heartbeat while studying) | — | ~12 |
| Coin/board sync (15-min cadence + on pause ≥3 min apart; user doc + weekly + overall) | — | ~15 |
| Groups list + chat open (30 msgs + live updates) + members sheet | ~50 | — |
| 3 messages (message + member doc) | — | 6 |
| Auto backup (meta + 1–2 chunks) | — | ~3 |
| **Total** | **~109** | **~36** |

A **light** user (opens the app, sees Home, studies a little): ~20 reads, ~10 writes.

At **500 DAU**:

* 40 % engaged / 60 % light (realistic): **~28 000 reads**, **~10 000 writes**, deletes ≈ 0 → well inside.
* 100 % engaged (worst case): ~54 500 reads (≈ 9 % over), ~18 000 writes (inside).
  Deletes only occur on account deletion / leaving groups / shrinking backups (tiny).

### 9b. v0.3.1 — Coin Loot and सवाल-जवाब

Estimated from the code (each changed document is one read **for every phone listening**; a 20-question game,
2 players, both phones online the whole time, heartbeats every 40 s, host cleans up after 30 min):

| One 20-question game, 2 players | Writes | Reads | Deletes |
|---|---|---|---|
| Lobby: create (room + code + player) 3, join 2, ready 2, start 1 | 8 | ~22 (code + room lookup, listener start, lobby changes) | — |
| सवाल-जवाब mode: per question = question 1 + answer 1 + reveal 1 | 60 | 120 (3 changes × 2 phones × 20) | — |
| Fastest Finger: per question = question 1 + ~1.6 answers + reveal 1 | ~72 | ~144 | — |
| Heartbeats ("मैं हूँ", 40 s; ~10 min Q&A / ~5 min FFF game) | 16–30 | 32–60 | — |
| Settlement (once) | 1 | 2 | — |
| Cleanup by host (reads the lists, deletes everything) | — | ~45–55 | ~45–55 |
| **Total, 2 players** | **≈ 100** | **≈ 250** | **≈ 50** |
| 4 players (2-vs-2), Fastest Finger 20 | ≈ 150 | ≈ 650 | ≈ 90 |

Q&A, per **active** user per day (opens the list twice, opens 2 questions, asks 1, answers 2, says "correct" twice):
list 2 × 20 + answers 2 × ~5 + my-answer check ~3 + 1 photo = **~55 reads**; question 2 (+1 photo) + answers 3 × 2 +
votes 2 × 2 = **~12 writes**. A photo view = 1 read + up to 150 KB download.

At **500 DAU** (40 % engaged, as above): Phase 1 ≈ 28 000 reads / 10 000 writes. Adding **60 two-player Coin Loot
games** (≈ 15 000 reads, 6 000 writes) and **100 Q&A-active students** (≈ 5 500 reads, 1 200 writes) gives
**≈ 48 500 reads (97 % of 50 000)** and **≈ 17 000 writes (85 %)**. So: ~60 games/day is the comfortable ceiling
at 500 DAU on Spark; 4-player games cost ~2.6× a 2-player one. Levers: `LootRules.gamesPerDay` (10 per student, in the
app), `LootRules.heartbeat` (40 s), `QaRules.listPage` (20) / `listTtl` (5 min). Deletes (≈ 50 per game) are far
inside 20 000/day.

**Photos (no Storage on Spark):** compressed on the phone to ≤ 1024 px JPEG ≤ 150 KB and stored as Firestore
`bytes` in their own document, opened only on tap. Costs: (1) **egress** — Spark includes **10 GiB/month** of
Firestore network egress ≈ **70 000 photo opens/month (≈ 2 300/day)**; (2) **storage** — Firestore's free
**1 GiB** total ≈ **7 000 photos** (minus everything else, e.g. backups ~0.1–0.3 MB per student). With the cap of
5 photos/student/day this is the first Spark limit Q&A can hit: at ~50 photos/day the space fills in ~4 months.
Each photo carries `exp` = +120 days; turning on the TTL policy for `img` (§11 step 7) keeps it bounded. Uploads
(ingress) are free.

If a quota runs out, Spark stops serving Firestore until the daily reset (midnight Pacific ≈ 13:30 IST);
**nothing is billed** and the app silently degrades to offline (tested: permission/unavailable errors
leave local data untouched). Levers, all in `CloudBudget`: `commTopN`, `chatPage`, board TTLs,
`presenceEvery`, `coinSyncEvery`.

## 10. Running the tests

```bash
# rules (Firestore emulator, project demo-oprep, port 8085; Java required)
# 80 tests: rules + coinloot_qa + friends_together (v0.3.2) + challenges (v0.3.3), run one file at a time
cd /home/claude/oprep/firebase && npm install && npm test

# app (in-memory DocStore; no network)
cd /home/claude/oprep/app && flutter test
```

## 11. Console steps for the director (one time)

1. **Firestore → Rules:** paste the full contents of `firebase/firestore.rules`, click **Publish**.
   **v0.3.1: paste the updated rules again** (Coin Loot + सवाल-जवाब were added; without this every Coin Loot / Q&A
   action fails with "सर्वर ने यह नहीं माना").
2. **Firestore → Indexes:** nothing to add.
3. **Authentication → Sign-in method:** Google is already enabled. Make sure the **support email** is set
   (the console asks for it when enabling Google).
4. **Project settings → Your apps → Android `in.oprep.app`:** the upload key's SHA-1
   (`09:CE:84:E0:…:92:86:59`) is already registered — that is what the sideloaded APK uses. **Before the Play release**, also add the **Play App Signing**
   SHA-1 and SHA-256 (Play Console → App integrity), then download `google-services.json` again
   and replace `android/app/google-services.json` (otherwise Google sign-in fails on the Play-installed app
   with error 10).
5. **Google Cloud → OAuth consent screen:** if it says "Testing", set it to **In production**
   (app name OPrep, support email, privacy-policy URL); only the basic `email`/`profile` scopes are used,
   so no verification review is needed.
6. Optional later: App Check (Play Integrity) to make modified apps harder — not needed for Phase 1.
7. Optional (v0.3.1): **Firestore → TTL** — add TTL policies on field `exp` for the collection groups `loot`,
   `lootP`, `lootQ`, `lootA`, `lootCodes`, `lootInv` and `img`. If the console asks for billing, skip it: the app
   cleans up rooms by itself (§12.6); only old Q&A photos then stay until removed by hand.

Nothing else: no Functions, Storage, Analytics, RTDB or billing.

## 12. Coin Loot (v0.3.1) — design, rules, honest limits

### 12.1 What it is
A knowledge **challenge** for 2 players (1-on-1) or 4 (pairs, 2-vs-2) — friends (invite), group members (code sent
into the group chat) or anyone with the 6-letter room code. **No stranger matchmaking.** Everyone pays the same
**entry coins** (20 / 40 / 80, the host picks) into the **pot**. Words never used in the UI: जुआ / दाँव / bet / casino.
Coins are only ever earned by studying; nothing is bought, nothing is paid out as money or prizes.

* **Coins in the ledger** (`lib/core/coins.dart`): the entry is spent from the spendable balance (`spendFor`); at the end
  `lootPayout(payout, paid)` gives back up to the entry as a refund and puts anything above it in `lootEarned`.
  `rankEarned = earned − bonusEarned − lootEarned`, and `rankByDay` is not touched — so **Coin Loot winnings never move
  rank, level or the leaderboard** (and a loss never lowers them either: spending never did).
* **Modes.** *सवाल-जवाब*: turns alternate (question `i` belongs to team A when `i` is even, B when odd); the asking side
  sees 3 question **cards** (picked by the app from the chosen subject / current affairs / all subjects, options shuffled),
  touches one to send it — never typing; the other side answers (30 s). 10 or 20 questions. *Fastest Finger First*:
  the host's phone sends each question; options open 3 s after it arrives; the first touch by **server time** decides it.
  20–50 questions.
* **Scoring** (`tallyLoot`, `lootPayout`): share `s = max(1, pot ÷ questions)`, penalty `ceil(s/2)`.
  Right answer → `s` from the pot to that team. सवाल-जवाब wrong answer → `min(penalty, team's winnings)` back into the pot.
  Fastest Finger wrong first touch → `s` goes to the **other** team (stops random tapping). No answer → nothing moves.
  End: each team's winnings split equally between its members (an odd coin goes back to the pot), then the pot is split
  equally among all players, the last odd coins one each in seat order. **Total paid out = total put in**, nobody gets
  less than 0 (= nobody loses more than the entry). Tested over 3 000 random games (`community_v031_test.dart`).

### 12.2 Integrity without Cloud Functions — what the rules enforce (`firestore.rules`, `loot…`)
| Check | How |
|---|---|
| Entry = room's entry; pot = entry × players | create: `pot == entry`, own `lootP.paid == entry` in the same batch; join: add only yourself, `pot == old + entry`, `paid == entry`; leave (lobby, not host): remove yourself, `pot == old − entry`, own player doc deleted |
| A player must have the coins | server `users/{uid}.earnedCoins ≥ entry` (the phone also checks the spendable balance) |
| Start | host only, room full, every player `ready`, teams 1–1 or 2–2 |
| Only your own answer, once | answer id = `"{i}_{uid}"`, `uid == auth.uid`, create-only (no update/delete during the game) |
| Server time, not phone clocks | `at == request.time` on questions, answers, heartbeats, settlement; Fastest Finger answers only from `q.at + 3 s` to `q.at + 23 s`; सवाल-जवाब answers only by the answering team and within `q.at + 30 s` |
| Answer hidden until the question closes | the question doc has no answer (`t` may not contain `a`/`x`/`xe`); it holds `h = sha256("rid:i:k:salt")` with a 128-bit random salt kept only on the asker's/host's phone; the reveal (`k`, `salt`) is accepted only from the question's author, only once, only if the hash matches, and only after someone answered or the time ran out; after the reveal no more answers are accepted |
| Questions in order | question `i` only after `i−1` is revealed; सवाल-जवाब: only the team whose turn it is; Fastest Finger: only the host |
| Conservation, settle once | `state → done` once; `pay` has exactly the players as keys, every value an int ≥ 0, sum == pot; `why == "end"` only after the last question is revealed; `why == "left"` only if the named player's heartbeat is > 60 s old (server time); `why == "cancel"` only by the host in the lobby with everybody's full entry back. Nothing is revealed or asked after `done` |
| Invites | only to confirmed friends, only for your own room; only the invitee reads them |

### 12.3 The answer lock (commit–reveal) and its honest limits
* Nobody can read the right answer from Firestore before the question closes, and the asker/host **cannot change the
  answer after seeing the replies** (the hash was fixed before anyone answered).
* **Limit 1 — the question bank is inside the app.** Every phone has the same question bank (that is how cards are
  picked offline). A *modified* app could look the answer up in its own files. Ordinary students using the real app
  never see it before the reveal. Fix later: Phase 2 (Blaze + Cloud Functions serving questions from the server) or
  App Check.
* **Limit 2 — the asker knows the answer.** In सवाल-जवाब that is the game (the asker is the quizmaster and sees it on
  the card). In Fastest Finger the host's phone holds the keys; the real app never shows them during the game.
* **Limit 3 — rules can check that the payout adds up, not that it is the right split.** Every phone recomputes the
  split from the same documents (deterministic: earliest server time, ties by uid, only answers before `closedAt`,
  only questions closed before `endAt`). If the host's `pay` differs, the phone re-reads the documents once; if it still
  differs it credits **its own** result, shows a warning and offers *Report* (`reports/` kind `loot`). Coins are on the
  phone anyway (§4), so a modified app could always change its own balance; Coin Loot does not make that worse and
  never touches leaderboard coins.
* **Limit 4 — network latency.** Server time decides who was first, but the question still reaches a fast phone a bit
  earlier than a slow one (typically < 1 s; the 3-second countdown starts when each phone receives the question).

### 12.4 Disconnects — the 60-second rule (shown to students in the lobby and in "How it works")
Every phone writes "I'm here" (`lootP.seen = server time`) every 40 s while the room is open.
If a player is silent for **more than 60 s**:
* the player's **partner is still there** (pairs) → the game **continues** (the partner asks/answers for the team);
* otherwise — the other player in 1-on-1 is gone, a whole team is gone, the player holding the open question's lock is
  gone, or the Fastest Finger host is gone → the game **ends there**: coins from questions already played stay, the rest
  of the pot is split equally (before the start: full entry back). Any remaining player's phone writes this settlement
  (`why: "left"`, `gone: uid`); the rules check that `uid`'s heartbeat really is > 60 s old.
The student-facing sentence: "कोई 60 सेकंड से अधिक बाहर रहे: जोड़ी में साथी हो तो खेल चलता रहेगा; नहीं तो खेल वहीं
रुकेगा — जितने प्रश्न हो चुके उनके सिक्के पक्के, बाकी पॉट सबमें समान।"

### 12.5 Budget
See §9b (≈ 100 writes, ≈ 250 reads, ≈ 50 deletes for a 20-question 2-player game). Listeners exist **only while a
room screen is open**, only on that room (room doc + its `lootP`, `lootQ`, `lootA`). Max 10 challenges per student
per day (in the app).

### 12.6 Room expiry and cleanup
Every Coin Loot doc has `exp` (= created + 6 h). The host's phone deletes a finished room (all sub-docs + code) 30 min
after it ended (next time Coin Loot is opened); after `exp` **anyone** signed in may delete it (rules), and the phone of
any player who still has an unfinished entry for a vanished room gets the entry back. Optional: a TTL policy (§11 step 7)
removes forgotten rooms automatically (TTL does not delete sub-collections by itself — set it on each collection group).
*Honest limit:* if a player's app was closed when a game ended and they reopen it only after the host has deleted the
room (≥ 30 min later), their phone cannot see the result and returns the entry instead.

## 13. सवाल-जवाब (Q&A, v0.3.1)

### 13.1 Who can do what
* **Ask:** anyone logged in (under-18 → same guardian-consent rule as login; checked again before posting).
* **Answer:** only students whose answers on this phone are **≥ 60 % correct over ≥ 50 answered questions** (sum of
  `Progress.qa`: correct ÷ attempts) **and** who have **≥ 100 earned coins on the server**. Others see:
  "जब आपके 60% से ज़्यादा उत्तर सही होने लगेंगे, तब जवाब दे पाएँगे" (+ their current % and count).
* **Verified (✅ सत्यापित):** when **3 eligible students** say "सही है", **or** the asker marks it ("यही सही है").
  Nobody can vote on their own answer; one vote per student (`v/{voter}` doc, create-only).
* **Coins:** the answerer gets **5 coins** when an answer becomes verified, **max 25 per day**; checked when Q&A opens
  (≤ once per 30 min). These are normal study coins (they count for rank, bounded by §4).

### 13.2 Rules (firestore.rules, `qa…`)
* Daily counters live in `qaUser/{uid}` (owner-only) and must be bumped **in the same batch** as the post
  (like chat's `lastMessageAt`): **10 questions, 30 answers, 5 photos per 24 h**, **≥ 60 s between questions,
  ≥ 20 s between answers**, server-time stamps; a new day only 24 h after `dayStart`.
* Question: own uid, own username (checked against `users/{uid}`), text 5–600, counters start at 0, `hidden=false`.
* Answer: id = author's uid (one per question), text 2–800, eligibility (`qaUser.acc ≥ 60`, `att ≥ 50`, server
  `earnedCoins ≥ 100`), question not hidden, question's `ans` +1 in the same batch.
* Photo: only together with the question, `bytes` ≤ 153 600 (150 KB), counts toward the 5/day.
* Report: one per student per post/answer (marker doc), counter +1 in the same batch, **`hidden` must become true at
  3**; hidden posts are not listable (`list` requires `hidden == false`, except your own) and not readable by others.
  Each report also goes to `reports/` for the ALFA team (kind `qa_q`/`qa_a`, first 480 chars).

### 13.3 Safety on the phone
Phone numbers, emails, links and the Hindi/English abuse list are masked by the same `maskMessage` as group chat
before anything is sent. **Block** hides a student's questions/answers on your phone (also saved in your `qaUser.bl`).
**No direct messages** anywhere in Q&A.

### 13.4 Honest limits
* Accuracy/attempts are **reported by the app** (`qaUser.acc`/`att`, attempts can only go up); the server can only add
  the `earnedCoins ≥ 100` check. A modified app could claim eligibility — reports and auto-hide are the backstop.
* "3 eligible votes" trusts the same self-reported eligibility.
* Daily caps are per account (a second Google account gets its own caps).

### 13.5 Photos
On the phone: pick (gallery or camera, no camera permission needed) → decode → longest side ≤ 1024 px → JPEG quality
82→40 until ≤ 150 KB (then 80 % smaller, repeat) in a background isolate (`compressPhoto`, unit-tested). Stored as
`bytes` in `qa/{qid}/img/0` and loaded only when the student taps "फ़ोटो देखने के लिए छुएँ". Costs: §9b.

### 13.6 Lines the privacy page needs (not edited here — director's legal page)
Hindi:
* "सवाल-जवाब: आप जो प्रश्न, उत्तर और फ़ोटो डालते हैं, वे OPrep में login किए हुए दूसरे छात्रों को आपके username के साथ दिखते हैं। फ़ोन नंबर, ईमेल और लिंक भेजने से पहले अपने-आप छिपा दिए जाते हैं।"
* "हर प्रश्न और उत्तर पर 'रिपोर्ट करें' है; 3 रिपोर्ट मिलने पर वह अपने-आप छिप जाता है और ALFA टीम उसे देखती है। सवाल-जवाब में सीधे संदेश (DM) नहीं हैं।"
* "फ़ोटो आपके फ़ोन पर छोटी करके (अधिकतम 150 KB) हमारे सर्वर (Firebase, मुंबई) में रखी जाती है और 120 दिन बाद हटाई जा सकती है। खाता मिटाने पर आपकी फ़ोटो मिटा दी जाती हैं और आपके प्रश्न-उत्तर 'हटाया गया उपयोगकर्ता' के नाम से रह जाते हैं।"
English:
* "Q&A: the questions, answers and photos you post are visible to other logged-in OPrep students together with your username. Phone numbers, emails and links are hidden automatically before posting."
* "Every question and answer has a 'Report' button; after 3 reports it is hidden automatically and reviewed by the ALFA team. There are no direct messages in Q&A."
* "Photos are made smaller on your phone (max 150 KB), stored on our server (Firebase, Mumbai) and may be removed after 120 days. When you delete your account your photos are deleted and your questions/answers remain as 'deleted user'."


## 14. Friends: "study together" and what a friend can see (v0.3.2)

### 14.1 Data and who can read it
* `friendStatus/{uid}` — written by the owner together with the presence heartbeat (every 4 min, only while the
  study tracker is counting; rules: owner only, `lastActive == request.time`, ≥ 60 s between writes, fixed field
  set). Fields: `studying`, `todayMin`, `day`, `streak`, `lastActive`, the **subject name only** (`subj`/`subjE`,
  empty when the student turns off Settings › "दोस्तों को दिखाएँ कि मैं क्या पढ़ रहा हूँ"), and the current
  study-together group + its minutes (`tg`, `tgMin`). **No scores, percentages, mistakes or topic-level detail.**
* **Read: the owner, and only mutual friends** — `get` is allowed when `friends/{owner}/list/{reader}.status == 'ok'`,
  which the rules only allow after *both* students accepted. `list` is never allowed (no browsing of statuses).
  Removing or blocking a friend deletes that link, so the friend loses access immediately (emulator test).
* `togetherInv/{uid}/list/{gid}` — created only by a mutual friend who is a member of the same group, at most 3 h
  validity; read/delete by the receiver (the sender may delete too).
* `groups/{gid}/together/s` — members only (same as group chat). Host creates (`invited`), guest sets `live`,
  either sets `done`.
* Account deletion also deletes `friendStatus/{uid}`.

### 14.2 Flow
Friend row / friend sheet → "साथ पढ़ें" → host picks the topic with the shared topic picker → the app reuses a
group that already contains both students, or creates a 2-person group and adds the friend → writes the session doc
and the invite in one batch → host's Study Room timer starts. The friend sees an in-app banner (Home and Study Room;
inbox checked every 4 min and when the app opens) and, **only if notifications were already allowed**, a phone
notification (`oprep/device` → `notify`; no new permission, `POST_NOTIFICATIONS` was already declared). On "जुड़ें"
the same topic opens and both Study Rooms show "आप 25 मि · @राहुल 22 मि" (partner's minutes = last heartbeat +
elapsed time while live; the card re-reads the partner's status about once a minute while it is on screen).
Chat = the existing group chat (1 message / 2 min). "ख़त्म करें" sets `done`; both phones show the summary.

### 14.3 Budget
Per studying student: +1 write / 4 min (friendStatus, same cadence as presence), +1 inbox query / 4 min while the
app is open. Friends list: 1 read per accepted friend when the list opens. During a together session: ~2 reads/min
while the Study Room card is visible. Well inside Spark for the expected numbers (see §9).

### 14.4 Lines the privacy page needs (director's legal page — not edited here)
See the v0.3.2 release report (Hindi + English lines).

### Changing the username ("मेरी प्रोफ़ाइल", v0.3.2)

One batch from the phone: `set usernames/<new> {uid}` + `update users/<uid> {username, updatedAt}` +
`delete usernames/<old>`. The rules already allow exactly this (create of a free name with own uid;
`users` update only if the new name is reserved for the caller via `getAfter`; delete only of a name the
caller owns). A taken name fails the whole batch (the app shows "यह username किसी और का है").
Leaderboard entries carry the username and pick up the new one on the next sync (`syncNow(force: true)`
runs right after the change). Emulator tests: `friends_together.test.mjs` → "username बदलना".

## 15. Challenges, notifications, FCM (v0.3.3)

**challenges/{a}_{b}_{0|1|2}** — a = challenger, b = friend. Fields: `a, b, an, bn, kind (mcq|math|grammar), title, exam, ref,
att, seed, n, ids (mcq: "subject|questionId") | items (math/grammar: [{p, o, a, x?, s?}]), state (open|playing|done|declined),
ar {score, correct, ms}, br {…}, at, acceptedAt, doneAt`.
- **Create:** only a (= `request.auth.uid`, `an` = own username from `users/{uid}`), only when both friend docs are `ok`,
  id must be one of the 3 slots → at most 3 open per direction (spam limit); `ar` bounded (score ≤ 15·n, correct ≤ n,
  ms ≥ 400·n), `n` 3–20, `ids`/`items` length = n, `at == request.time`, state `open`, no `br`.
- **Update:** only b, while still mutual friends — accept (`open → playing`, `acceptedAt` = server time, within 48 h of `at`),
  decline (`open → declined`), own result once (`→ done`, bounded `br`, `doneAt` = server time, within 49 h). Nothing else
  can change, so the set (seed/ids/items/att/n) and a's points are immutable.
- **Read:** only a and b (list queries must filter `a == me` or `b == me`). **Delete:** a or b (take back / clean up /
  account deletion). Removing a friend deletes the challenges between them (app).
- **Honest limit:** without Functions the scores are client-computed (bounded by rules). Stakes are small (game points,
  ≤ 3 bonus wins × 10 coins/day, bonus coins never count for level/rank/leaderboard — like Coin Loot winnings).
- **friends/{uid}/list/{other}.ch** (bool): "friend request + challenge"; the challenge itself waits on the challenger's
  phone and is created automatically once the request is accepted.

**Notifications.** While the app is alive, Firestore listeners (challenges a==me / b==me, my friends list, lootInv, groups
I'm in; together invites keep their 4-min poll) → native `notify` with an Android channel per type (`oprep_challenge`,
`oprep_friend`, `oprep_together`, `oprep_group`, `oprep_loot`) and a stable tag. Per-type switches (Settings), Android 13
permission asked once with a full-sentence reason after the first challenge/friend action. Budget: 5 listeners × ≤30 docs
on app start, then only changed docs.

**FCM (app closed).** `users/{uid}/private/push {t: [tokens], lang, off: [types], at}` — owner-only (existing rule).
Token created only after login (`firebase_messaging_auto_init_enabled=false`), removed on logout/account deletion.
Cloud Functions in `../firebase/functions` (TypeScript, asia-south1) send the same tags, so a phone never shows the same
event twice. **Not deployed** — needs Blaze; see `../firebase/functions/DEPLOY.md`.

## आयु और 18 से कम (20 दिसं, निदेशक)
- ऐप खुलते ही पहला प्रश्न: "क्या आप 18+ हैं?" (स्व-घोषणा, `AppState.adult`); दोनों उत्तर login तक जाते हैं, कोई रोक नहीं। जन्मतिथि भरी हो तो वही निर्णायक (`AppState.isMinor`)।
- 13 से कम का खाता नहीं (`minAppAge = 13`); 13–17 को अभिभावक-सहमति।
- 18 से कम: पढ़ाई, लीडरबोर्ड (प्रदर्शन दिखता है) चालू; चैट, दोस्ती, चैलेंज, साथ-पढ़ाई, ग्रुप, Coin Loot, सवाल-जवाब बंद (`CloudService.isMinor/social`, त्रुटि कुंजी `cl_minor`)।
- सीमा: यह ताला केवल ऐप-कोड में है; छेड़ा हुआ ऐप लाँघ सकता है। सर्वर-नियम से पक्का करना और "नाबालिग केवल नाबालिग के दोस्त" के लिए सार्वजनिक `minor` फ़ील्ड + Firestore rules deploy चाहिए (निदेशक की हाँ पर)।
