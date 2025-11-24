# ⚡ RuneForge

**Mystical rune NFT system on Stacks blockchain**

## Overview

RuneForge lets you craft, collect, and trade magical power runes as NFTs. Each rune represents unique spells and elemental powers.

## Features

### ✨ Core
- **Master Forging**: Admin creates runes
- **Public Forging**: Adepts craft their own
- **Batch Forging**: Up to 10 runes at once

### 🔮 Rune Data
- **Sigil**: Unique symbol
- **Spell**: Magic ability
- **Element**: Power type
- **Power**: Strength level

### 🛡️ Protection
- **Seal**: Block transfers
- **Proxies**: Delegate management
- **Bind Rights**: Transfer permissions

### 💎 Market
- Custom pricing
- 5% tribute fee (max 20%)
- Auto payments
- Quick list/unlist

## Functions

### User
```clarity
(public-forge-rune sigil spell element power)
(bind-rune rune-id sender recipient)
(list-rune rune-id price)
(buy-rune rune-id)
(activate-seal rune-id)
(shatter-rune rune-id)
```

### Admin
```clarity
(forge-rune recipient sigil spell element power)
(batch-forge recipient count base-sigil spell element)
(add-forge-adept user)
(set-essence-cost new-cost)
(set-tribute-rate new-rate)
(close-forge / open-forge)
```

### Read
```clarity
(get-rune-codex rune-id)
(rune-balance-of owner)
(total-runes-forged)
(get-rune-value rune-id)
```

## Errors

| Code | Description |
|------|-------------|
| u100 | Master only |
| u101 | Not rune owner |
| u102 | Rune not forged |
| u103 | Forge locked |
| u104 | Max reached |
| u105 | Batch overflow |
| u106 | Forge dormant |
| u107 | Invalid tribute |
| u108 | Rune exists |
| u109 | No essence |
| u110 | Bind blocked |

## Config

- **Max**: 10,000 runes
- **Tribute**: 5% (0-20%)
- **Cost**: Free
- **Status**: Active

## Deploy

```bash
clarinet deploy --mainnet
clarinet test
```

---

**RuneForge**: Craft power, bind magic. ⚡🔮