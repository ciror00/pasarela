'use client'

import { useEffect, useState } from 'react'
import { useAccount, useReadContract, useWriteContract, useWaitForTransactionReceipt } from 'wagmi'
import { formatUnits, keccak256, parseEventLogs, parseUnits, toHex } from 'viem'
import { GATEWAY, MERCHANT, TOKEN } from '@/lib/contracts'

const EXPLORER_TX = 'https://base-sepolia.blockscout.com/tx/'

export function PayForm() {
  // BLOQUE 1 · ¿Quién está conectado?
  const { address, isConnected } = useAccount()
  const [input, setInput] = useState('10')

  // BLOQUE 2 · Lecturas: no cuestan gas, van directo al RPC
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

  // BLOQUE 3 · Escrituras y sus recibos
  const approve = useWriteContract()
  const pay = useWriteContract()
  const approveReceipt = useWaitForTransactionReceipt({ hash: approve.data })
  const payReceipt = useWaitForTransactionReceipt({ hash: pay.data })

  // BLOQUE 4 · Releer de la cadena cuando una transacción se confirma (TODO 1 y 2)
  useEffect(() => {
    if (approveReceipt.isSuccess) refetchAllowance()
  }, [approveReceipt.isSuccess, refetchAllowance])

  useEffect(() => {
    if (payReceipt.isSuccess) {
      refetchBalance()
      refetchAllowance()
    }
  }, [payReceipt.isSuccess, refetchBalance, refetchAllowance])

  // BLOQUE 5 · Pantallas de espera
  if (!isConnected) return <p>Conectá tu wallet para pagar.</p>
  if (decimals === undefined) return <p>Cargando token...</p>

  // BLOQUE 6 · Del texto del usuario al monto en unidades mínimas (TODO 3)
  let amount = 0n
  let amountError = ''
  try {
    amount = parseUnits(input || '0', decimals)
  } catch {
    amountError = 'Ingresá un monto válido'
  }
  const needsApproval = (allowance ?? 0n) < amount

  // BLOQUE 7 · Acciones: aprobar y pagar (TODO 4 y 5)
  const onApprove = () =>
    approve.writeContract({ ...TOKEN, functionName: 'approve', args: [GATEWAY.address, amount] })

  const onPay = () => {
    const orderRef = keccak256(toHex(crypto.randomUUID()))
    pay.writeContract({ ...GATEWAY, functionName: 'pay', args: [MERCHANT, amount, orderRef] })
  }

  // BLOQUE 8 · Estados de la transacción y errores (TODO 8 y 9)
  const waitingSignature = approve.isPending || pay.isPending
  const confirming = approveReceipt.isLoading || payReceipt.isLoading
  const disabled = waitingSignature || confirming || !!amountError || amount === 0n
  const error = pay.error ?? approve.error

  // BLOQUE 9 · El id del recibo sale del evento PaymentReceived (TODO 10)
  const receiptId = payReceipt.data
    ? parseEventLogs({ abi: GATEWAY.abi, logs: payReceipt.data.logs, eventName: 'PaymentReceived' })[0]?.args
        .receiptId
    : undefined

  // BLOQUE 10 · Lo que se dibuja en pantalla (TODO 6 y 7)
  return (
    <section style={{ display: 'grid', gap: 12 }}>
      <p>
        Saldo: {formatUnits(balance ?? 0n, decimals)} {symbol}
      </p>

      <label>
        Monto <input value={input} onChange={(e) => setInput(e.target.value)} />
      </label>
      {amountError && <p>{amountError}</p>}

      {needsApproval ? (
        <button onClick={onApprove} disabled={disabled}>
          1. Aprobar
        </button>
      ) : (
        <button onClick={onPay} disabled={disabled}>
          2. Pagar
        </button>
      )}

      {waitingSignature && <p>Esperando tu firma en la wallet...</p>}
      {confirming && <p>Confirmando la transacción...</p>}
      {error && <p>Error: {error.message.split('\n')[0]}</p>}

      {payReceipt.isSuccess && pay.data && (
        <p>
          Pago confirmado. Recibo #{receiptId?.toString()} ·{' '}
          <a href={EXPLORER_TX + pay.data} target="_blank" rel="noreferrer">
            ver transacción
          </a>
        </p>
      )}
    </section>
  )
}