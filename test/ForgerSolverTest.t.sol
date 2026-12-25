// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import { Test } from "forge-std/Test.sol";
import { Forger } from "../src/Forger.sol";
import { ForgerFactory } from "../src/ForgerFactory.sol";

contract ForgerSolverTest is Test {

    ForgerFactory public factory;
    Forger public forger;

    bytes signature = hex"f73465952465d0595f1042ccf549a9726db4479af99c27fcf826cd59c3ea7809402f4f4be134566025f4db9d4889f73ecb535672730bb98833dafb48cc0825fb1c";
    uint256 amount = 100 ether;
    address receiver = 0x1D96F2f6BeF1202E4Ce1Ff6Dad0c2CB002861d3e;
    bytes32 salt = 0x044852b2a670ade5407e78fb2863c51de9fcb96542a07186fe3aeda6bb8a116d;
    uint256 deadline = 115792089237316195423570985008687907853269984665640564039457584007913129639935;

    function setUp() public {

        address player = vm.addr(1);

        factory = new ForgerFactory();
        forger = Forger(factory.createInstance(player));
    }

    /// Test Plan:
    /// 1. Get the 64 bytes signature from the 65 bytes one
    /// 2. Call createNewTokensFromOwnerSignature with 
    ///     64 bytes signature (assuming 65 bytes one is 
    ///     already used) from Forger
    /// 3. Assert

    function testForgerSolver() public {

    }
}