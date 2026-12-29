// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, Actor} from "@goodbuild/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

interface PaymentObserver { function onFixturePayment() external; }

contract CallbackDollar is ERC20 {
    PaymentObserver private observer;
    uint256 public callbacks;

    constructor() ERC20("Test Dollar", "TEST") {}
    function mint(address to, uint256 amount) external { _mint(to, amount); }
    function observe(PaymentObserver next) external { observer = next; }

    function _update(address from, address to, uint256 amount) internal override {
        super._update(from, to, amount);
        PaymentObserver next = observer;
        if (address(next) != address(0)) {
            delete observer;
            ++callbacks;
            next.onFixturePayment();
        }
    }
}

import {ZoboDuel8cca} from "../ZoboDuel8cca.sol";

contract ZoboDuel8ccaTest is Test, PaymentObserver {
    CallbackDollar private gd;
    ZoboDuel8cca private app;
    Actor private guest;
    Actor private another;
    bool private nestedBlocked;

    function setUp() public {
        gd = new CallbackDollar();
        app = new ZoboDuel8cca(gd, address(this));
        guest = newActor();
        another = newActor();
        gd.mint(address(this), 10000 ether);
        gd.mint(address(guest), 10000 ether);
        gd.approve(address(app), 10000 ether);
        
    }

    function testExploitUnauthorizedCall() public {
        app.startGame(100 ether);
        expectRevert(guest, address(app), abi.encodeCall(app.cancelGame, (0)), "only the starter cancels");
        expectRevert(guest, address(app), abi.encodeCall(app.drop, (0, 3)), "no moves before someone joins");
        expectRevert(guest, address(app), abi.encodeCall(app.claimTime, (0)), "nothing to claim");
    }

    function testExploitReentrancy() public {
        gd.observe(this);
        app.startGame(100 ether);
        assertEq(gd.callbacks(), 1, "ERC20 observer ran during payment");
        assertTrue(nestedBlocked, "the nested operation was blocked");
        assertEq(app.held(), 100 ether, "one stake held");
    }

    function onFixturePayment() external {
        require(msg.sender == address(gd));
        try app.startGame(100 ether) {} catch { nestedBlocked = true; }
    }

    function testOwnerIsTheWalletPassedIn() public {
        assertEq(app.publisher(), address(this), "the wallet passed in is the publisher");
    }

    
}
