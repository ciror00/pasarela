import { gatewayAbi } from '@/abi/gateway'
import { tokenAbi } from '@/abi/token'

export const TOKEN = {
  address: process.env.NEXT_PUBLIC_TOKEN_ADDRESS as `0x${string}`,
  abi: tokenAbi,
} as const
export const GATEWAY = {
  address: process.env.NEXT_PUBLIC_GATEWAY_ADDRESS as `0x${string}`,
  abi: gatewayAbi,
} as const
export const MERCHANT = process.env.NEXT_PUBLIC_MERCHANT_ADDRESS as `0x${string}`