import { describe, it, expect, beforeEach } from "vitest";

interface StakeInfo {
  amount: bigint;
  startBlock: bigint;
  lastClaimBlock: bigint;
}

interface MockContract {
  admin: string;
  paused: boolean;
  totalSupply: bigint;
  rewardPool: bigint;
  balances: Map<string, bigint>;
  allowances: Map<string, bigint>; // Key: `${owner}_${spender}`
  stakedBalances: Map<string, bigint>;
  stakeInfo: Map<string, StakeInfo>;
  MAX_SUPPLY: bigint;
  TRANSFER_FEE_BASIS_POINTS: bigint;
  BASIS_POINTS: bigint;
  REWARD_RATE_PER_BLOCK: bigint;
  MIN_LOCKUP_BLOCKS: bigint;
  currentBlock: bigint; // Mock block height

  isAdmin(caller: string): boolean;
  setPaused(caller: string, pause: boolean): { value: boolean } | { error: number };
  fundRewards(caller: string, amount: bigint): { value: boolean } | { error: number };
  mint(caller: string, recipient: string, amount: bigint): { value: boolean } | { error: number };
  burn(caller: string, amount: bigint): { value: boolean } | { error: number };
  transfer(caller: string, recipient: string, amount: bigint): { value: boolean } | { error: number };
  approve(caller: string, spender: string, amount: bigint): { value: boolean } | { error: number };
  transferFrom(caller: string, owner: string, recipient: string, amount: bigint): { value: boolean } | { error: number };
  stake(caller: string, amount: bigint): { value: boolean } | { error: number };
  claimRewards(caller: string): { value: bigint } | { error: number };
  unstake(caller: string): { value: boolean } | { error: number };
  calculateRewards(account: string): bigint;
}

const mockContract: MockContract = {
  admin: "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM",
  paused: false,
  totalSupply: 0n,
  rewardPool: 0n,
  balances: new Map(),
  allowances: new Map(),
  stakedBalances: new Map(),
  stakeInfo: new Map(),
  MAX_SUPPLY: 1000000000000000n,
  TRANSFER_FEE_BASIS_POINTS: 50n,
  BASIS_POINTS: 10000n,
  REWARD_RATE_PER_BLOCK: 100n,
  MIN_LOCKUP_BLOCKS: 144n,
  currentBlock: 1000n, // Starting block

  isAdmin(caller: string) {
    return caller === this.admin;
  },

  setPaused(caller: string, pause: boolean) {
    if (!this.isAdmin(caller)) return { error: 100 };
    this.paused = pause;
    return { value: pause };
  },

  fundRewards(caller: string, amount: bigint) {
    if (!this.isAdmin(caller)) return { error: 100 };
    if (amount <= 0n) return { error: 106 };
    // Simulate transfer from admin to contract (assume admin has balance)
    const adminBal = this.balances.get(caller) || 0n;
    if (adminBal < amount) return { error: 101 };
    this.balances.set(caller, adminBal - amount);
    this.rewardPool += amount;
    return { value: true };
  },

  mint(caller: string, recipient: string, amount: bigint) {
    if (!this.isAdmin(caller)) return { error: 100 };
    if (amount <= 0n) return { error: 106 };
    if (this.totalSupply + amount > this.MAX_SUPPLY) return { error: 103 };
    this.balances.set(recipient, (this.balances.get(recipient) || 0n) + amount);
    this.totalSupply += amount;
    return { value: true };
  },

  burn(caller: string, amount: bigint) {
    if (this.paused) return { error: 104 };
    if (amount <= 0n) return { error: 106 };
    const bal = this.balances.get(caller) || 0n;
    if (bal < amount) return { error: 101 };
    this.balances.set(caller, bal - amount);
    this.totalSupply -= amount;
    return { value: true };
  },

  transfer(caller: string, recipient: string, amount: bigint) {
    if (this.paused) return { error: 104 };
    if (amount <= 0n) return { error: 106 };
    const bal = this.balances.get(caller) || 0n;
    if (bal < amount) return { error: 101 };
    const fee = (amount * this.TRANSFER_FEE_BASIS_POINTS) / this.BASIS_POINTS;
    const net = amount - fee;
    this.balances.set(caller, bal - amount);
    this.balances.set(recipient, (this.balances.get(recipient) || 0n) + net);
    this.totalSupply -= fee;
    return { value: true };
  },

  approve(caller: string, spender: string, amount: bigint) {
    if (this.paused) return { error: 104 };
    const key = `${caller}_${spender}`;
    this.allowances.set(key, amount);
    return { value: true };
  },

  transferFrom(caller: string, owner: string, recipient: string, amount: bigint) {
    if (this.paused) return { error: 104 };
    if (amount <= 0n) return { error: 106 };
    const ownerBal = this.balances.get(owner) || 0n;
    if (ownerBal < amount) return { error: 101 };
    const key = `${owner}_${caller}`;
    const allowance = this.allowances.get(key) || 0n;
    if (allowance < amount) return { error: 109 };
    const fee = (amount * this.TRANSFER_FEE_BASIS_POINTS) / this.BASIS_POINTS;
    const net = amount - fee;
    this.balances.set(owner, ownerBal - amount);
    this.balances.set(recipient, (this.balances.get(recipient) || 0n) + net);
    this.allowances.set(key, allowance - amount);
    this.totalSupply -= fee;
    return { value: true };
  },

  stake(caller: string, amount: bigint) {
    if (this.paused) return { error: 104 };
    if (amount <= 0n) return { error: 106 };
    const bal = this.balances.get(caller) || 0n;
    if (bal < amount) return { error: 101 };
    if (this.stakeInfo.has(caller)) return { error: 107 };
    this.balances.set(caller, bal - amount);
    this.stakedBalances.set(caller, amount);
    this.stakeInfo.set(caller, { amount, startBlock: this.currentBlock, lastClaimBlock: this.currentBlock });
    return { value: true };
  },

  calculateRewards(account: string): bigint {
    const info = this.stakeInfo.get(account);
    if (!info) return 0n;
    const blocksPassed = this.currentBlock - info.lastClaimBlock;
    return info.amount * blocksPassed * this.REWARD_RATE_PER_BLOCK;
  },

  claimRewards(caller: string) {
    if (this.paused) return { error: 104 };
    const rewards = this.calculateRewards(caller);
    if (rewards <= 0n) return { error: 108 };
    if (this.rewardPool < rewards) return { error: 108 };
    this.rewardPool -= rewards;
    this.balances.set(caller, (this.balances.get(caller) || 0n) + rewards);
    const info = this.stakeInfo.get(caller)!;
    this.stakeInfo.set(caller, { ...info, lastClaimBlock: this.currentBlock });
    return { value: rewards };
  },

  unstake(caller: string) {
    if (this.paused) return { error: 104 };
    const info = this.stakeInfo.get(caller);
    if (!info || info.amount <= 0n) return { error: 102 };
    if (this.currentBlock - info.startBlock < this.MIN_LOCKUP_BLOCKS) return { error: 110 };
    const rewards = this.calculateRewards(caller);
    if (rewards > 0n) {
      if (this.rewardPool < rewards) return { error: 108 };
      this.rewardPool -= rewards;
      this.balances.set(caller, (this.balances.get(caller) || 0n) + rewards);
    }
    const amount = info.amount;
    this.stakedBalances.delete(caller);
    this.stakeInfo.delete(caller);
    this.balances.set(caller, (this.balances.get(caller) || 0n) + amount);
    return { value: true };
  },
};

describe("Guild Token Contract", () => {
  beforeEach(() => {
    mockContract.admin = "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM";
    mockContract.paused = false;
    mockContract.totalSupply = 0n;
    mockContract.rewardPool = 0n;
    mockContract.balances = new Map();
    mockContract.allowances = new Map();
    mockContract.stakedBalances = new Map();
    mockContract.stakeInfo = new Map();
    mockContract.currentBlock = 1000n;
  });

  it("should mint tokens when called by admin", () => {
    const result = mockContract.mint(mockContract.admin, "ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N", 1000n);
    expect(result).toEqual({ value: true });
    expect(mockContract.balances.get("ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N")).toBe(1000n);
    expect(mockContract.totalSupply).toBe(1000n);
  });

  it("should prevent minting over max supply", () => {
    const result = mockContract.mint(mockContract.admin, "ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N", mockContract.MAX_SUPPLY + 1n);
    expect(result).toEqual({ error: 103 });
  });

  it("should burn tokens", () => {
    mockContract.mint(mockContract.admin, "ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N", 500n);
    const result = mockContract.burn("ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N", 200n);
    expect(result).toEqual({ value: true });
    expect(mockContract.balances.get("ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N")).toBe(300n);
    expect(mockContract.totalSupply).toBe(300n);
  });

  it("should transfer tokens with fee", () => {
    mockContract.mint(mockContract.admin, "ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N", 1000n);
    const result = mockContract.transfer("ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N", "ST3NBRSFKX28FQ2ZJ1MAKX58HKHSDGNV5N3D2TVP9", 1000n);
    expect(result).toEqual({ value: true });
    const fee = (1000n * 50n) / 10000n; // 5n
    expect(mockContract.balances.get("ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N")).toBe(0n);
    expect(mockContract.balances.get("ST3NBRSFKX28FQ2ZJ1MAKX58HKHSDGNV5N3D2TVP9")).toBe(1000n - fee);
    expect(mockContract.totalSupply).toBe(1000n - fee);
  });

  it("should stake tokens", () => {
    mockContract.mint(mockContract.admin, "ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N", 500n);
    const result = mockContract.stake("ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N", 200n);
    expect(result).toEqual({ value: true });
    expect(mockContract.balances.get("ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N")).toBe(300n);
    expect(mockContract.stakedBalances.get("ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N")).toBe(200n);
    expect(mockContract.stakeInfo.get("ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N")?.startBlock).toBe(1000n);
  });

  it("should prevent unstake before lockup", () => {
    mockContract.mint(mockContract.admin, "ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N", 500n);
    mockContract.stake("ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N", 500n);
    mockContract.currentBlock += 100n; // Less than 144
    const result = mockContract.unstake("ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N");
    expect(result).toEqual({ error: 110 });
  });

  it("should not allow actions when paused", () => {
    mockContract.setPaused(mockContract.admin, true);
    const transferResult = mockContract.transfer("ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N", "ST3NBRSFKX28FQ2ZJ1MAKX58HKHSDGNV5N3D2TVP9", 10n);
    expect(transferResult).toEqual({ error: 104 });
    const stakeResult = mockContract.stake("ST2CY5V39NHDP5P0TPZYYPCZ24AT6AWmS5GTKJK5N", 10n);
    expect(stakeResult).toEqual({ error: 104 });
  });
});