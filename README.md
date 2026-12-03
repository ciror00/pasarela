# Pasarela de pago Web3

Pasarela de pago sobre **Base Sepolia** (Layer 2 de prueba de Ethereum, chain id `84532`), desarrollada en el Curso 4 de la Diplomatura de Posgrado en Blockchain (LICDIA · UNLu).

Un cliente paga con un token ERC-20 propio, recibe un NFT como comprobante y el comercio retira su saldo cuando quiere.

| Pieza | Qué hace |
| --- | --- |
| `PagoToken` | ERC-20 de pago (6 decimales, con `permit`) |
| `PaymentReceipt` | NFT ERC-721 que funciona como recibo; solo el gateway puede acuñarlo |
| `PaymentGateway` | Cobra en el token, acuña el recibo, acredita el saldo al comercio y retiene una comisión |
| Frontend | App Next.js para conectar la wallet, aprobar y pagar |

## Estructura del repositorio

```
.
├── contracts/            Proyecto Foundry
│   ├── src/              PagoToken, PaymentReceipt y PaymentGateway
│   ├── test/             Tests unitarios, fuzz e invariantes (handler en test/handlers/)
│   ├── script/           Scripts de deploy
│   ├── metadata/         Imagen del recibo
│   ├── lib/              Dependencias (forge-std y OpenZeppelin 5.6.1)
│   └── foundry.toml
└── web/                  Frontend Next.js + wagmi 2 + viem 2 + RainbowKit 2
    ├── abi/              ABI generados desde los contratos
    ├── app/              Páginas, layout y proveedores
    ├── components/       PayForm (aprobar y pagar)
    └── lib/              Configuración de wagmi y direcciones de los contratos
```

## 1. Requisitos previos

| Herramienta | Versión | Para qué | Cómo verificar |
| --- | --- | --- | --- |
| Git | cualquiera reciente | Clonar el repo y sus submódulos | `git --version` |
| Foundry | 1.x | Compilar, testear y desplegar contratos | `forge --version` |
| Node.js | 20.9 o superior | Frontend | `node -v` |
| npm | el que trae Node | Dependencias del frontend | `npm -v` |
| MetaMask (u otra wallet de navegador) | — | Firmar desde el frontend | — |

Además:

- **Una wallet nueva, solo para este proyecto**, sin fondos reales.
- **ETH de Base Sepolia** para el gas. Se pide en los faucets de la [documentación de Base](https://docs.base.org/base-chain/network-information/network-faucets). Si solo tenés ETH de Sepolia, podés pasarlo con el puente a Base Sepolia.
- **Un `projectId` de WalletConnect**, gratuito, creado en [Reown Cloud](https://cloud.reown.com).
- **La metadata del recibo subida a IPFS** (por ejemplo, con Pinata): la imagen y un JSON que apunte a ella. Se necesita el CID del JSON.

> **Windows con WSL:** trabajá dentro del sistema de archivos de Linux (por ejemplo `~/pasarela`), no en `/mnt/c/...`. En el disco de Windows, `npm install` y los builds son mucho más lentos, y Next.js no detecta los cambios de archivos.

## 2. Clonar el repositorio

```bash
git clone --recurse-submodules <url-del-repo> pasarela
cd pasarela
```

Si las dependencias de Foundry no se descargaron (`contracts/lib/` vacía):

```bash
cd contracts
forge install foundry-rs/forge-std OpenZeppelin/openzeppelin-contracts@v5.6.1
cd ..
```

## 3. Variables de entorno

Hay **dos archivos**, uno por subproyecto. **Ninguno se sube al repo**: ambos están en `.gitignore`. Los archivos `*.example` sí se versionan, como plantilla.

### 3.1 `contracts/.env` (Foundry)

```bash
BASE_SEPOLIA_RPC_URL=https://sepolia.base.org
OWNER_ADDRESS=0x...        # dirección de tu wallet (la del keystore)
TOKEN_ADDRESS=0x...        # se completa después de desplegar PagoToken
RECEIPT_ADDRESS=0x...      # se completa después de desplegar PaymentReceipt
```

> **La clave privada nunca va en el `.env`.** Se guarda cifrada en el keystore de Foundry (paso 4.1) y se usa con `--account`.

Para cargar las variables en la terminal, en cada terminal nueva:

```bash
cd contracts
set -a; source .env; set +a
```

### 3.2 `web/.env.local` (Next.js)

```bash
NEXT_PUBLIC_WC_PROJECT_ID=tu_project_id_de_reown
NEXT_PUBLIC_TOKEN_ADDRESS=0x...      # PagoToken
NEXT_PUBLIC_GATEWAY_ADDRESS=0x...    # PaymentGateway
NEXT_PUBLIC_MERCHANT_ADDRESS=0x...   # comercio que recibe los pagos
```

> Las variables `NEXT_PUBLIC_*` terminan en el navegador de cualquier usuario: **nunca pongas secretos ahí**. Next.js las lee al iniciar `npm run dev` y al hacer `npm run build`; si las cambiás, reiniciá.

> Si editás los `.env` desde Windows, guardalos con finales de línea **LF** (no CRLF), o limpialos con `sed -i 's/\r$//' .env`.

## 4. Contratos: compilar, testear y desplegar

Todos los comandos de esta sección se corren **desde `contracts/`**.

### 4.1 Wallet en el keystore de Foundry (una sola vez)

```bash
cast wallet import curso-dapps --interactive   # pide la clave (oculta) y una contraseña
cast wallet address --account curso-dapps       # esta dirección va en OWNER_ADDRESS
cast balance $(cast wallet address --account curso-dapps) --ether --rpc-url https://sepolia.base.org
```

Si tu keystore tiene otro nombre, reemplazá `curso-dapps` en todos los comandos.

### 4.2 Compilar y testear

```bash
forge build
forge test -vv                                         # unitarios, fuzz e invariantes
forge test --gas-report                                # gas por función
forge coverage --no-match-coverage "(test|script|lib)" # cobertura
```

### 4.3 Desplegar (en este orden)

Las direcciones se encadenan: el gateway necesita las del token y el NFT.

**Paso 1 · PagoToken**

```bash
set -a; source .env; set +a
forge script script/DeployPagoToken.s.sol --rpc-url base_sepolia \
  --account curso-dapps --sender $OWNER_ADDRESS \
  --broadcast --verify --verifier sourcify --chain 84532
```

Copiá la dirección que imprime (`PagoToken desplegado en: 0x...`) en `TOKEN_ADDRESS` del `.env`. También queda en `broadcast/DeployPagoToken.s.sol/84532/run-latest.json`.

**Paso 2 · PaymentReceipt**

```bash
forge create src/PaymentReceipt.sol:PaymentReceipt \
  --rpc-url $BASE_SEPOLIA_RPC_URL --account curso-dapps --broadcast \
  --verify --verifier sourcify --chain 84532 \
  --constructor-args $OWNER_ADDRESS
```

Copiá la dirección de `Deployed to: 0x...` en `RECEIPT_ADDRESS` del `.env`.

**Paso 3 · PaymentGateway**

1. En `script/DeployGateway.s.sol`, revisá que `setReceiptURI("ipfs://...")` tenga **el CID del JSON** de tu recibo (no el de la imagen).
2. Recargá el `.env` y desplegá. Primero simulá y después enviá:

```bash
set -a; source .env; set +a

# simulación: no envía nada
forge script script/DeployGateway.s.sol --rpc-url $BASE_SEPOLIA_RPC_URL \
  --account curso-dapps --sender $OWNER_ADDRESS

# deploy real
forge script script/DeployGateway.s.sol --rpc-url $BASE_SEPOLIA_RPC_URL \
  --account curso-dapps --sender $OWNER_ADDRESS \
  --broadcast --verify --verifier sourcify --chain 84532
```

El script hace tres transacciones: despliega el gateway (comisión de 250 bps = 2,5 %), lo registra como `minter` del NFT y fija la URI del recibo. Copiá la dirección que imprime (`PaymentGateway: 0x...`).

> `setMinter` solo funciona si `OWNER_ADDRESS` es el dueño del NFT desplegado en el paso 2.

### 4.4 Comprobar el despliegue

```bash
export GATEWAY_ADDRESS=0x...   # la del paso 3

cast call $RECEIPT_ADDRESS "minter()(address)" --rpc-url $BASE_SEPOLIA_RPC_URL      # = GATEWAY_ADDRESS
cast call $RECEIPT_ADDRESS "receiptURI()(string)" --rpc-url $BASE_SEPOLIA_RPC_URL   # ipfs://...
```

Los contratos verificados se ven en `https://base-sepolia.blockscout.com/address/<dirección>`, pestaña **Contract**.

### 4.5 Pago de prueba desde la terminal (opcional)

```bash
export MERCHANT=0x...   # cualquier otra dirección

# 10 tokens con 6 decimales = 10000000
cast send $TOKEN_ADDRESS "mint(address,uint256)" $OWNER_ADDRESS 10000000 --account curso-dapps --rpc-url $BASE_SEPOLIA_RPC_URL
cast send $TOKEN_ADDRESS "approve(address,uint256)" $GATEWAY_ADDRESS 10000000 --account curso-dapps --rpc-url $BASE_SEPOLIA_RPC_URL
cast send $GATEWAY_ADDRESS "pay(address,uint256,bytes32)" $MERCHANT 10000000 $(cast keccak "orden-1") --account curso-dapps --rpc-url $BASE_SEPOLIA_RPC_URL

cast call $GATEWAY_ADDRESS "pending(address)(uint256)" $MERCHANT --rpc-url $BASE_SEPOLIA_RPC_URL   # 9750000
```

## 5. Frontend: instalar y levantar

### 5.1 Generar los ABI (desde `contracts/`)

Cada vez que cambie un contrato:

```bash
cd contracts
forge build
echo "export const gatewayAbi = $(forge inspect PaymentGateway abi --json) as const;" > ../web/abi/gateway.ts
echo "export const tokenAbi = $(forge inspect PagoToken abi --json) as const;" > ../web/abi/token.ts
cd ..
```

### 5.2 Instalar dependencias

```bash
cd web
npm install
```

### 5.3 Configurar `web/.env.local`

Con las direcciones del paso 4 y tu `projectId` (ver la sección 3.2).

### 5.4 Levantar en desarrollo

```bash
npm run dev
```

Abrí `http://localhost:3000`, conectá la wallet en **Base Sepolia** y probá el flujo: saldo, **1. Aprobar**, **2. Pagar** y el recibo con el link a Blockscout.

> La cuenta de la wallet necesita **ETH de Base Sepolia** para el gas y **saldo de PagoToken**. Si no lo tiene, acuñale tokens desde la terminal con `mint` (sección 4.5), usando esa dirección.

### 5.5 Build de producción

```bash
npm run build
npm run start      # sirve el build en http://localhost:3000
```

## 6. Problemas frecuentes

| Síntoma | Causa | Solución |
| --- | --- | --- |
| `environment variable "..." not found` en un script | Falta la variable en `contracts/.env` | Completarla y volver a cargar el `.env` |
| `odd number of digits` en `cast` | La variable está vacía o tiene un `\r` al final (CRLF) | `sed -i 's/\r$//' .env` y volver a cargar |
| `insufficient funds for gas` | Sin ETH en Base Sepolia (o pedido en Sepolia) | Faucet de Base Sepolia, o el puente desde Sepolia |
| Sourcify responde `429` | Límite de pedidos | Esperar un minuto y repetir con `forge verify-contract` |
| `Can't resolve '@x402/...'` en `npm run build` | Dependencias opcionales de los conectores de wagmi | `npm install @x402/core @x402/evm @x402/svm @x402/extensions` |
| `No projectId found` en el build | `NEXT_PUBLIC_WC_PROJECT_ID` vacío o `.env.local` en otra carpeta | Revisar `web/.env.local` y volver a correr el build |
| `BigInt literals are not available...` | `target` de TypeScript bajo | `"target": "ES2020"` en `web/tsconfig.json` |
| Los ABI quedan vacíos (`= as const;`) | `forge inspect` se corrió fuera de `contracts/` | Correrlo desde `contracts/` (sección 5.1) |
| La página no se actualiza al guardar | El repo está en `/mnt/c` (WSL) | Mover el repo a `~/`, o reiniciar `npm run dev` |
| El saldo aparece en 0 | La cuenta de MetaMask no tiene tokens | Acuñarle con `mint` a esa dirección |

## 7. Despliegue actual (Base Sepolia)

| Contrato | Dirección |
| --- | --- |
| PagoToken (PGT) | [`0xc1e6f9804522f08bfd45f1e5b195d47a6efc6535`](https://base-sepolia.blockscout.com/address/0xc1e6f9804522f08bfd45f1e5b195d47a6efc6535) |
| PaymentReceipt (RCPT) | [`0x71A433237486068744132722504C7Ff214AF77a8`](https://base-sepolia.blockscout.com/address/0x71A433237486068744132722504C7Ff214AF77a8) |
| PaymentGateway | [`0x0D694344cd92cE9cB16085d029e30A8AC731F5fF`](https://base-sepolia.blockscout.com/address/0x0D694344cd92cE9cB16085d029e30A8AC731F5fF) |

Owner: `0xDC556B9a671EE4B10b7c008F3bB827a3df4F45c8` · Comisión: 250 bps (2,5 %) · Red: Base Sepolia (`84532`).

> Proyecto educativo desplegado en una red de prueba. No usar con fondos reales.