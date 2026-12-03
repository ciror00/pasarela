'use client'

import { ConnectButton } from '@rainbow-me/rainbowkit'
import { PayForm } from '@/components/PayForm'

export default function Home() {
  return (
    <main style={{ maxWidth: 480, margin: '40px auto', fontFamily: 'sans-serif', display: 'grid', gap: 16 }}>
      <h1>Pasarela Web3</h1>
      <ConnectButton />
      <PayForm />
    </main>
  )
}