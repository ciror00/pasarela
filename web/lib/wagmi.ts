import { getDefaultConfig } from '@rainbow-me/rainbowkit'
import { http } from 'wagmi'
import { baseSepolia } from 'wagmi/chains'

export const config = getDefaultConfig({
  appName: 'Pasarela Web3',
  projectId: process.env.NEXT_PUBLIC_WC_PROJECT_ID!,
  chains: [baseSepolia],
  transports: { [baseSepolia.id]: http() },
  ssr: true,
})