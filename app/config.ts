import { 
  CONTRACT_ADDRESSES, 
  ACTIVE_NETWORK,
  BIOMETRIC_ORACLE_ADDRESS,
  isZeroAddress,
} from "@/app/lib/contracts";

type PaymentMethod = "native" | "usdc" | "usdt";
type RewardVerificationMode = "zk" | "chainlink";

function configuredAddress(address?: string | null): `0x${string}` | null {
  return isZeroAddress(address) ? null : (address as `0x${string}`);
}

function configuredWorkflowId(value?: string | null): `0x${string}` | null {
  if (!value) return null;
  return /^0x0{64}$/i.test(value) ? null : (value as `0x${string}`);
}

function resolveDefaultPaymentMethod(): PaymentMethod {
  const requested = process.env.NEXT_PUBLIC_DEFAULT_PAYMENT_METHOD;
  if (requested === "native" || requested === "usdc" || requested === "usdt") {
    return requested === "usdt" && !configuredAddress(process.env.NEXT_PUBLIC_USDT_ADDRESS)
      ? "usdc"
      : requested;
  }

  return configuredAddress(process.env.NEXT_PUBLIC_USDT_ADDRESS) ? "usdt" : "usdc";
}

function resolveRewardVerificationMode(): RewardVerificationMode {
  const requested = process.env.NEXT_PUBLIC_REWARD_VERIFICATION_MODE;
  if (requested === "zk" || requested === "chainlink") {
    return requested;
  }

  return configuredAddress(CONTRACT_ADDRESSES.EFFORT_VERIFIER)
    ? "zk"
    : "chainlink";
}

/**
 * Demo mode flag — controls whether fabricated demo content (curated sample
 * classes, hardcoded metrics) is shown. Reads NEXT_PUBLIC_ENABLE_DEMO_CLASS_CATALOG.
 * Defaults to false so production never shows fake data.
 */
export const DEMO_MODE = process.env.NEXT_PUBLIC_ENABLE_DEMO_CLASS_CATALOG === "true";

export const CONTRACTS = {
  // Avalanche Fuji Testnet Addresses
  avalanche: {
    spinToken: CONTRACT_ADDRESSES.SPIN_TOKEN,
    incentiveEngine: CONTRACT_ADDRESSES.INCENTIVE_ENGINE,
    classFactory: CONTRACT_ADDRESSES.CLASS_FACTORY,
    biometricOracle: BIOMETRIC_ORACLE_ADDRESS,
    // Stablecoin addresses (Avalanche Fuji Testnet)
    usdc: "0x5425890298aed601595a70AB815c96711a31Bc65", // Fuji USDC
    usdt: configuredAddress(process.env.NEXT_PUBLIC_USDT_ADDRESS),
  },
  // Kite AI Testnet - Agent Settlement & Attestations
  // Network details: https://docs.gokite.ai/kite-chain/1-getting-started/network-information
  kite: {
    chainId: 2368,
    chainName: "KiteAI Testnet",
    rpcUrl: "https://rpc-testnet.gokite.ai",
    explorerUrl: "https://testnet.kitescan.ai",
    bundlerRpcUrl: "https://bundler-service.staging.gokite.ai/rpc/",
    // Agent Passport / AA Wallet — deployed via gokite-aa-sdk
    // Set via env var when deployed; null until then.
    agentVault: configuredAddress(process.env.NEXT_PUBLIC_KITE_AGENT_VAULT) as `0x${string}` | null,
    aaWallet: configuredAddress(process.env.NEXT_PUBLIC_KITE_AA_WALLET) as `0x${string}` | null,
    // USDC on Kite testnet (may differ from Fuji USDC)
    usdc: configuredAddress(process.env.NEXT_PUBLIC_KITE_USDC_ADDRESS) ?? "0x5425890298aed601595a70AB815c96711a31Bc65",
  },
} as const;

export const CHAIN_CONFIG = {
  defaultChainId: ACTIVE_NETWORK.id,
  explorerUrl: ACTIVE_NETWORK.explorerUrl,
} as const;

export const SUI_CONFIG = {
  // Deployed Sui Move Package ID (Testnet) — see docs/DEPLOYMENT.md
  // Contains: spinsession (telemetry, sessions, coaches) + spin_token (SPIN rewards)
  // Sui is telemetry/sessions only. Reward minting and channel settlement
  // both flow through IncentiveEngine on Avalanche (see docs/ARCHITECTURE.md).
  packageId:
    process.env.NEXT_PUBLIC_SUI_PACKAGE_ID ||
    "0x51542d1d4b43763d58e6f91f845f63157d5fc59bd95ead54dc370b0898d1185c",
  network: "testnet" as const,
  // Optional: Gas station for sponsored transactions (gasless onboarding)
  gasStationUrl: process.env.NEXT_PUBLIC_SUI_GAS_STATION_URL,
} as const;

export const ZK_CONFIG = {
  // Noir verifier contract address for effort threshold proofs
  // Uses ULTRA_VERIFIER from deployed contracts (with fallback to env)
  verifierAddress:
    configuredAddress(process.env.NEXT_PUBLIC_NOIR_VERIFIER_ADDRESS) ??
    configuredAddress(CONTRACT_ADDRESSES.ULTRA_VERIFIER),
  // Circuit type: "effort_threshold" | "composite"
  defaultCircuit: "effort_threshold" as const,
} as const;

export const CHAINLINK_CONFIG = {
  // Chainlink Runtime Environment (CRE) configuration for biometric oracle
  // NOTE: CRE workflow is not yet deployed — pending Chainlink Early Access approval.
  // Forwarder and workflowId will be null until a real CRE DON is provisioned.
  forwarder:
    configuredAddress(process.env.NEXT_PUBLIC_CHAINLINK_FORWARDER) ??
    configuredAddress(CONTRACT_ADDRESSES.CRE_FORWARDER),
  workflowId: configuredWorkflowId(process.env.NEXT_PUBLIC_CHAINLINK_WORKFLOW_ID),
  gasLimit: 300000,
} as const;

export const REWARD_VERIFICATION = {
  mode: resolveRewardVerificationMode(),
  zkEnabled: configuredAddress(CONTRACT_ADDRESSES.EFFORT_VERIFIER) !== null,
  chainlinkEnabled: configuredAddress(BIOMETRIC_ORACLE_ADDRESS) !== null,
} as const;

export const PAYMENT_CONFIG = {
  // Default payment method: "native" (AVAX) | "usdc" | "usdt"
  defaultMethod: resolveDefaultPaymentMethod(),
  // Instructor revenue share (70-90%)
  defaultInstructorShare: 8000, // 80%
  // Protocol fee (10-30%)
  defaultProtocolFee: 2000, // 20%
} as const;

export const AI_SERVICE_CONFIG = {
  // Venice AI for agent reasoning (preferred for real-time coach decisions)
  venice: {
    apiKey: process.env.VENICE_API_KEY,
    enabled: !!process.env.VENICE_API_KEY,
  },
  // Gemini as fallback for route generation and chat
  gemini: {
    apiKey: process.env.GEMINI_API_KEY,
    enabled: !!process.env.GEMINI_API_KEY,
  },
} as const;

export const AI_CONFIG = {
  provider: "venice" as const,
  model: "gemini-2.0-flash-exp", // Fallback / current stable
  experimentalModel: "gemini-3.0-flash-preview", // New frontier model
  features: {
    voiceInput: true,
    routeLibrary: true,
    advancedPrompts: true,
  },
  limits: {
    maxRouteLength: 200, // km
    maxDuration: 180, // minutes
    maxPromptLength: 500,
  },
} as const;

// Dawn Chorus — the Rive Realm rhythm ride built alongside SpinChain (see
// docs/RIVE-REALM.md). It is hosted by Rive and opens in a new tab rather than
// in-app: the app's @rive-app/react-canvas runtime cannot load a scripting
// .riv, the file is ~25 MB, and Rive sends X-Frame-Options: DENY.
export const DAWN_CHORUS_URL = "https://rive.app/realm/posts/dawn-chorus-yjpg99";
