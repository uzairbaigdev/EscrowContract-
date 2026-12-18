# Escrow Contract

A Foundry project for an ETH escrow between a buyer and seller. The buyer deposits the exact agreed amount, confirms delivery to release payment, or the seller can refund the buyer while the escrow remains funded.

## Build and test

```sh
forge build
forge test
```

## Deploy locally with Anvil

Start Anvil in one terminal:

```sh
anvil
```

In a second WSL terminal, set the seller and escrow amount in wei. The broadcasting account becomes the buyer. This example escrows 1 ETH:

```sh
export ESCROW_SELLER=0x70997970C51812dc3A010C7d01b50e0d17dc79C8
export ESCROW_AMOUNT=1000000000000000000
forge script script/DeployEscrow.s.sol:DeployEscrowScript --rpc-url http://127.0.0.1:8545 --private-key <ANVIL_BUYER_PRIVATE_KEY> --broadcast
```

Forge prints the deployed Escrow address. Deposit the agreed amount from the buyer after deployment:

```sh
cast send <ESCROW_ADDRESS> "deposit()" --value 1ether --rpc-url http://127.0.0.1:8545 --private-key <ANVIL_BUYER_PRIVATE_KEY>
```

The buyer confirms delivery to release payment:

```sh
cast send <ESCROW_ADDRESS> "confirmDelivery()" --rpc-url http://127.0.0.1:8545 --private-key <ANVIL_BUYER_PRIVATE_KEY>
```

Or the seller can refund the buyer while the escrow is funded:

```sh
cast send <ESCROW_ADDRESS> "refundBuyer()" --rpc-url http://127.0.0.1:8545 --private-key <ANVIL_SELLER_PRIVATE_KEY>
```

Use Anvil development keys only on the local chain. Never commit private keys.
