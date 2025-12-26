// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract AuthorizationManager is Ownable {
    using ECDSA for bytes32;

    address public authorizedSigner;

    mapping(bytes32 => bool) public usedAuthorizations;

    event AuthorizationConsumed(bytes32 indexed authHash);

    constructor(address _signer) Ownable(msg.sender) {
        authorizedSigner = _signer;
    }

    function setAuthorizedSigner(address newSigner) external onlyOwner {
        authorizedSigner = newSigner;
    }

    function verifyAuthorization(
        address vault,
        address recipient,
        uint256 amount,
        uint256 nonce,
        bytes calldata signature
    ) external returns (bool) {

        bytes32 messageHash = keccak256(
            abi.encodePacked(
                vault,
                block.chainid,
                recipient,
                amount,
                nonce
            )
        );

        bytes32 ethSignedHash =
            MessageHashUtils.toEthSignedMessageHash(messageHash);

        require(!usedAuthorizations[ethSignedHash], "Authorization already used");

        address recoveredSigner = ECDSA.recover(ethSignedHash, signature);
        require(recoveredSigner == authorizedSigner, "Invalid signature");

        // consume authorization BEFORE returning
        usedAuthorizations[ethSignedHash] = true;

        emit AuthorizationConsumed(ethSignedHash);
        return true;
    }
}
