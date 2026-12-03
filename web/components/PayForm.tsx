'use client'

import { useEffect, useState } from 'react'
import { useAccount, useReadContract, useWriteContract, useWaitForTransactionReceipt } from 'wagmi'
import { formatUnits, keccak256, parseEventLogs, parseUnits, toHex } from 'viem'
import { GATEWAY, MERCHANT, TOKEN } from '@/lib/contracts'

export function PayForm() {
  const { address, isConnected } = useAccount()
  const [input, setInput] = useState('10')

  const { data: decimals } = useReadContract({ ...TOKEN, functionName: 'decimals' })
  const { data: symbol } = useReadContract({ ...TOKEN, functionName: 'symbol' })
  const { data: balance, refetch: refetchBalance } = useReadContract({
    ...TOKEN,
    functionName: 'balanceOf',
    args: address ? [address] : undefined,
    query: { enabled: !!address },
  })
  const { data: allowance, refetch: refetchAllowance } = useReadContract({
    ...TOKEN,
    functionName: 'allowance',
    args: address ? [address, GATEWAY.address] : undefined,
    query: { enabled: !!address },
  })

  const approve = useWriteContract()
  const pay = useWriteContract()
  const approveReceipt = useWaitForTransactionReceipt({ hash: approve.data })
  const payReceipt = useWaitForTransactionReceipt({ hash: pay.data })

  // TODO 1: useEffect que haga refetchAllowance() cuando approveReceipt.isSuccess sea true
  // TODO 2: useEffect que haga refetchBalance() y refetchAllowance() cuando payReceipt.isSuccess sea true

  if (!isConnected) return <p>Conectá tu wallet para pagar.</p>
  if (decimals === undefined) return <p>Cargando token...</p>

  const amount = parseUnits(input || '0', decimals) // TODO 3: protegerlo con try/catch si el texto no es un número
  const needsApproval = (allowance ?? 0n) < amount

  // TODO 4: onApprove -> approve.writeContract({ ...TOKEN, functionName: 'approve', args: [GATEWAY.address, amount] })
  // TODO 5: onPay -> generar orderRef = keccak256(toHex(crypto.randomUUID()))
  //         y llamar pay.writeContract({ ...GATEWAY, functionName: 'pay', args: [MERCHANT, amount, orderRef] })
  // TODO 6: mostrar saldo con formatUnits(balance ?? 0n, decimals) y el símbolo del token
  // TODO 7: si needsApproval, mostrar el botón "1. Aprobar"; si no, el botón "2. Pagar"
  // TODO 8: deshabilitar los botones mientras isPending (esperando firma) o isLoading del recibo (confirmando)
  // TODO 9: mostrar el error de approve.error / pay.error (usá error.message.split('\n')[0] para que sea corto)
  // TODO 10: cuando payReceipt.isSuccess, leer el id del recibo con
  //          parseEventLogs({ abi: GATEWAY.abi, logs: payReceipt.data.logs, eventName: 'PaymentReceived' })
  //          y mostrar un link a https://sepolia.basescan.org/tx/
}