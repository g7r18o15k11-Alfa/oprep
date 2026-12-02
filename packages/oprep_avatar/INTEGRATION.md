# Integrating oprep_avatar into the OPrep app (for CORE)

## pubspec.yaml (main app)

```yaml
dependencies:
  oprep_avatar:
    path: ../packages/oprep_avatar
```

Package dependencies:

- `flutter` (SDK)
- `material_ui: ^1.1.0`, the same package the app already uses

There are no other third-party packages.

## Fonts

The package uses the font families **`Mukta`** (text) and **`SpaceGrotesk`** (numbers) **by name**,
and does not bundle them. The app already declares both in its `pubspec.yaml`, so nothing needs to
change. If a future app (for example a Daroga app flavour) uses this package, it must declare the
same two families. The material icons `Icons.lock_rounded` and `Icons.info_outline_rounded` need
`uses-material-design: true`, which is already set.

## Android

- **No permissions** and **no manifest changes**.
- Haptics use `HapticFeedback` (`View.performHapticFeedback`), which needs no `VIBRATE`
  permission. Pass `haptic: false` to turn them off.
- minSdk 24 is fine. The package has no platform code.

## What the host must store and do

| Data | Who |
|---|---|
| `totalEarned` (lifetime, never decreases) | host |
| `spendable` = earned − spent | host |
| `owned` gear ids, `equipped` ids, power-up counts | host (e.g. shared_preferences now, Firebase later) |
| Applying power-up effects (hint, 50-50, streak shield, 2x coins) — **practice/battles only**, check `powerUp.isAllowedIn(mode)` | host |
| Calling `CoinBurst.show` every 5 study minutes, `showLevelUp` when `LevelSystem.didLevelUp(before, after)` | host |

Tip: when loading saved data, run `ShopCatalog.sanitize(savedEquipped, owned: owned)` so that old
or unknown ids are removed.

## Play Store notes

- The warrior holds a **cartoon toy blaster at rest**. It is never aimed at anyone, there is no
  shooting animation, and there is no blood or violence. Answer the IARC content-rating
  questionnaire honestly: cartoon/fantasy weapon shown, with no violence.
- Coins are earned only by studying and can never be bought with real money (the shop footer says
  this). Keep it that way. It avoids Play's real-money-gambling rules for "Coin Loot".
