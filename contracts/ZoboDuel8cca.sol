// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {GoodBuildContext} from "./goodbuild/GoodBuildContext.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

error AlreadySetUp();
error NotForThisWallet();
error CheckTheDetails();
error NotOpenRightNow();
error AlreadyDone();
error NothingToCollect();

abstract contract StudioApp is ReentrancyGuard, GoodBuildContext {
    using SafeERC20 for IERC20;

    IERC20 public immutable gd;
    /// The person this app belongs to: their own wallet, passed in, because GoodBuild's daily contract deploys it.
    address public publisher;
    /// G$ this app holds for people. Never more than its balance.
    uint256 public held;

    event MoneyIn(address indexed from, uint256 amount);
    event MoneyOut(address indexed to, uint256 amount);

    constructor(IERC20 gd_, address publisher_) {
        gd = gd_;
        if (publisher_ != address(0)) _start(publisher_);
    }

    /// Runs only while a pointer to the master is being created: a contract has no code until its creation ends.
    function setUp(address publisher_) external {
        if (address(this).code.length != 0 || publisher_ == address(0)) revert AlreadySetUp();
        _start(publisher_);
    }

    function _start(address publisher_) private {
        publisher = publisher_;
        _begin();
    }

    function _begin() internal virtual {}

    modifier onlyPublisher() {
        if (_msgSender() != publisher) revert NotForThisWallet();
        _;
    }

    function _take(uint256 amount) internal {
        if (amount == 0) revert CheckTheDetails();
        held += amount;
        emit MoneyIn(_msgSender(), amount);
        gd.safeTransferFrom(_msgSender(), address(this), amount);
    }

    function _give(address to, uint256 amount) internal {
        if (amount == 0) return;
        held -= amount;
        emit MoneyOut(to, amount);
        gd.safeTransfer(to, amount);
    }

    function _words(string calldata text) internal pure {
        if (bytes(text).length == 0 || bytes(text).length > 96) revert CheckTheDetails();
    }

    /// Longer writing: a page, a pitch, a message.
    function _long(string calldata text) internal pure {
        if (bytes(text).length == 0 || bytes(text).length > 280) revert CheckTheDetails();
    }

    /// Which records a page holds, newest first: the place after its newest one, and how many it has.
    function _page(uint256 count, uint256 back, uint256 size) internal pure returns (uint256 top, uint256 shown) {
        top = back > count / size ? 0 : count - back * size;
        shown = _min(top, size);
    }

    function _pages(uint256 count, uint256 size) internal pure returns (uint256) { return count == 0 ? 1 : (count + size - 1) / size; }

    function _min(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }
}

contract ZoboDuel8cca is StudioApp {
    constructor(IERC20 gd_, address publisher_) StudioApp(gd_, publisher_) {}

    error ColumnIsFull();
    error YourTimeRanOut();
    error NotYourTurn();
    error FinishAGameFirst();

    struct Game { uint256 id; address one; address two; uint256 stake; uint256 a; uint256 b; uint256 moves; uint256 deadline; address winner; uint8 state; }
    struct Look { uint256 time; uint256 pages; uint256 games; uint256 played; uint256 wins; uint256 atStake; Game[] yours; Game[] list; }

    uint256 public played;
    Game[] private games;
    mapping(address => uint256) public winsOf;
    /// The games a person is still in, six at most.
    mapping(address => uint256[]) private playing;

    function startGame(uint256 stake) external nonReentrant {
        _sit(_msgSender(), games.length);
        games.push(Game(games.length, _msgSender(), address(0), stake, 0, 0, 0, 0, address(0), 0));
        _take(stake);
    }

    function cancelGame(uint256 id) external nonReentrant {
        Game storage game = _game(id, 0);
        if (game.one != _msgSender()) revert NotForThisWallet();
        game.state = 3;
        _stand(game.one, id);
        _give(game.one, game.stake);
    }

    function joinGame(uint256 id, uint256 stake) external nonReentrant {
        Game storage game = _game(id, 0);
        if (game.one == _msgSender() || stake != game.stake) revert CheckTheDetails();
        _sit(_msgSender(), id);
        (game.two, game.state, game.deadline) = (_msgSender(), 1, block.timestamp + 1 days);
        _take(stake);
    }

    /// Each column is seven bits: six for discs and one always empty, so lines never wrap round the edge.
    function drop(uint256 id, uint256 column) external nonReentrant {
        Game storage game = _game(id, 1);
        if (block.timestamp > game.deadline) revert YourTimeRanOut();
        bool second = game.moves % 2 == 0;
        if (_msgSender() != (second ? game.two : game.one)) revert NotYourTurn();
        if (column > 6) revert CheckTheDetails();
        uint256 bit = 1 << (column * 7);
        uint256 row;
        while (row < 6 && (game.a | game.b) & bit != 0) { bit <<= 1; ++row; }
        if (row == 6) revert ColumnIsFull();
        uint256 mine = (second ? game.b : game.a) | bit;
        if (second) game.b = mine; else game.a = mine;
        ++game.moves;
        game.deadline = block.timestamp + 1 days;
        if (_line(mine)) _finish(game, _msgSender());
        else if (game.moves == 42) {
            game.state = 2;
            ++played;
            _stand(game.one, id);
            _stand(game.two, id);
            _give(game.one, game.stake);
            _give(game.two, game.stake);
        }
    }

    /// Either player can end it once the clock runs out. The one who was waiting wins.
    function claimTime(uint256 id) external nonReentrant {
        Game storage game = _game(id, 1);
        if (_msgSender() != game.one && _msgSender() != game.two) revert NotForThisWallet();
        if (block.timestamp <= game.deadline) revert NotOpenRightNow();
        _finish(game, game.moves % 2 == 0 ? game.one : game.two);
    }

    function _game(uint256 id, uint8 state) private view returns (Game storage game) {
        if (id >= games.length || games[id].state != state) revert NotOpenRightNow();
        return games[id];
    }

    function _finish(Game storage game, address winner) private {
        (game.winner, game.state) = (winner, 2);
        _stand(game.one, game.id);
        _stand(game.two, game.id);
        ++winsOf[winner];
        ++played;
        _give(winner, game.stake * 2);
    }

    function _sit(address who, uint256 id) private {
        if (playing[who].length == 6) revert FinishAGameFirst();
        playing[who].push(id);
    }

    function _stand(address who, uint256 id) private {
        uint256[] storage ids = playing[who];
        for (uint256 i; i < ids.length; ++i) if (ids[i] == id) { ids[i] = ids[ids.length - 1]; ids.pop(); return; }
    }

    function _line(uint256 discs) private pure returns (bool) {
        uint256 pairs = discs & (discs >> 1);
        if (pairs & (pairs >> 2) != 0) return true;
        for (uint256 step = 6; step < 9; ++step) {
            pairs = discs & (discs >> step);
            if (pairs & (pairs >> (step * 2)) != 0) return true;
        }
        return false;
    }

    function look(address user, uint256 back) external view returns (Look memory v) {
        (uint256 top, uint256 size) = _page(games.length, back, 12);
        v = Look(block.timestamp, _pages(games.length, 12), games.length, played, winsOf[user], held, new Game[](playing[user].length), new Game[](size));
        for (uint256 i; i < v.yours.length; ++i) v.yours[i] = games[playing[user][i]];
        for (uint256 i; i < size; ++i) v.list[i] = games[top - 1 - i];
    }
}
