# PlayEarn Guild

A blockchain-powered play-to-earn gaming platform that solves the problem of unfair economies and lack of player ownership in traditional gaming by enabling true asset interoperability, sustainable reward distribution, and community governance — all on-chain.

---

## Overview

PlayEarn Guild consists of five main smart contracts that together form a decentralized, transparent, and sustainable ecosystem for gamers and developers:

1. **Guild Token Contract** – Issues and manages the platform's governance and reward token.
2. **Game NFT Contract** – Handles creation, ownership, and trading of interoperable in-game assets.
3. **Rewards Pool Contract** – Distributes earnings based on verified gameplay performance.
4. **Governance DAO Contract** – Enables community voting on game updates and economic parameters.
5. **Oracle Integration Contract** – Verifies off-chain game data for fair play and reward triggering.

---

## Features

- **Governance tokens** with staking for rewards and voting power  
- **Interoperable NFTs** for in-game items, characters, and assets across multiple games  
- **DAO-driven decisions** on game balancing, tokenomics, and new features  
- **Performance-based rewards** to prevent bot farming and ensure fair play  
- **Sustainable economy** through token burning and staking mechanisms  
- **Oracle-verified gameplay** for anti-cheat and real-time achievement tracking  
- **Asset trading** with royalties to creators and players  
- **Community pools** for collaborative earning events  

---

## Smart Contracts

### Guild Token Contract
- Mint, burn, and transfer platform tokens
- Staking mechanisms for yield farming and governance boosts
- Deflationary controls like burn-on-transaction fees

### Game NFT Contract
- Mint and manage NFTs for game assets (e.g., weapons, avatars)
- Support for metadata updates and interoperability standards
- Royalty enforcement on secondary sales

### Rewards Pool Contract
- Accumulate and distribute tokens based on player milestones
- Automated payouts with anti-abuse thresholds
- Integration with staking for bonus multipliers

### Governance DAO Contract
- Token-weighted voting on proposals (e.g., reward rates, game rules)
- On-chain execution of approved changes
- Quorum requirements and proposal lifecycles

### Oracle Integration Contract
- Secure feeds from game servers for score verification
- Trigger rewards and NFT updates based on real-world gameplay
- Data integrity checks to prevent manipulation

---

## Installation

1. Install [Clarinet CLI](https://docs.hiro.so/clarinet/getting-started)
2. Clone this repository:
   ```bash
   git clone https://github.com/yourusername/playearn-guild.git
   ```
3. Run tests:
    ```bash
    npm test
    ```
4. Deploy contracts:
    ```bash
    clarinet deploy
    ```

## Usage

Each smart contract operates independently but integrates with others for a complete play-to-earn experience.
Refer to individual contract documentation for function calls, parameters, and usage examples.

## License

MIT License