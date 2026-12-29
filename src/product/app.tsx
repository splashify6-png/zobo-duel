import type { Address } from "viem";
import { CircleDot } from "lucide-react";
import { ZoboDuel8ccaAbi, ZoboDuel8ccaAddress } from "../contracts";
import { chain, publicClient } from "../lib/chain";
import { G, P, T, gd, left, many, none, same, who, type Ctx, type Product, type View } from "../studio/kit";
import { Cells } from "../studio/scenes";

const address = ZoboDuel8ccaAddress[chain.id];
const load = (user: Address, at: bigint) => publicClient.readContract({ address: address!, abi: ZoboDuel8ccaAbi, functionName: "look", args: [user, at], authorizationList: undefined });
type Data = Awaited<ReturnType<typeof load>>;
const sample: Data = { time: T, pages: 1n, games: 58n, played: 51n, wins: 6n, atStake: G(1400), yours: [
  { id: 57n, one: P(2), two: P(1), stake: G(100), a: (1n << 21n) | (1n << 22n) | (1n << 14n) | (1n << 29n), b: (1n << 28n) | (1n << 23n) | (1n << 15n) | (1n << 35n), moves: 8n, deadline: T + 60000n, winner: P(1), state: 1 }], list: [
  { id: 56n, one: P(3), two: P(3), stake: G(250), a: 0n, b: 0n, moves: 0n, deadline: 0n, winner: P(3), state: 0 }, { id: 55n, one: P(4), two: P(5), stake: G(50), a: 0n, b: 0n, moves: 19n, deadline: 0n, winner: P(5), state: 2 }] };

function view({ d, me, now, go, chosen, choose }: Ctx<Data>): View {
  const moves = (g: Data["list"][number]) => g.state === 1 && (same(g.moves % 2n === 0n ? g.two : g.one, me) || now > Number(g.deadline));
  const game = d.yours.find((g) => g.id === chosen) ?? d.yours.find(moves) ?? d.yours.find((g) => g.state === 1) ?? d.yours[0] ?? d.list.find((g) => g.state === 1);
  const mover = game && (game.moves % 2n === 0n ? game.two : game.one), playing = game?.state === 1, inIt = game && (same(game.one, me) || same(game.two, me)), turn = playing && same(mover, me), late = playing && now > Number(game.deadline);
  return {
    scene: <Cells round cols={7} onPick={turn && !late ? (i) => go({ label: "Drop in column " + (i % 7 + 1), done: "Dropped", method: "drop", args: () => [game.id, BigInt(i % 7)], quick: true }) : undefined}
      cells={Array.from({ length: 42 }, (_, i) => { const bit = 1n << BigInt((i % 7) * 7 + 5 - Math.floor(i / 7)), one = game && game.a & bit, two = game && game.b & bit; return { name: "Column " + (i % 7 + 1) + (one ? ", red" : two ? ", yellow" : ", empty"), tone: one ? "on" as const : two ? "spark" as const : undefined }; })} />,
    stats: [["In play", gd(d.atStake)], ["Games played", String(d.played)], ["You’ve won", String(d.wins)]],
    title: !game || !inIt ? "Start a game" : !playing ? "Waiting for a player" : late ? (turn ? "Your time ran out" : "They ran out of time") : turn ? "Your move" : "Their move",
    text: !game || !inIt ? (game ? "Watching a live game above. Start your own or join one below." : "Pick what each player puts in. Winner takes both.") : !playing ? "Send the link to someone you can beat." : late ? "The other player can claim the win." : (same(game.one, me) ? "You’re red. " : "You’re yellow. ") + left(game.deadline, now) + (turn ? " to drop your disc." : " for them to play."),
    acts: [playing && inIt && late && { label: turn ? "Give them the win" : "Claim the win", done: turn ? "Game over" : "You win", method: "claimTime", args: () => [game.id] }, d.yours.length < 6 && !(turn && !late) && { label: "Start a game", done: "Game open. Send the link", method: "startGame", fields: [{ key: "stake", label: "Each player puts in (G$)", kind: "gd", hint: "50" }], args: (f) => [f.gd("stake")], spend: (f) => f.gd("stake") }, inIt && game.state === 0 && { label: "Cancel and get my G$ back", done: "Game cancelled", method: "cancelGame", args: () => [game.id] }],
    extra: d.yours.length > 1 && <section className="panel" aria-label="Your games"><h2>Your games</h2>{d.yours.map((g) => {
      const shown = g.id === game?.id, name = g.state === 0 ? "No one yet" : who(same(g.one, me) ? g.two : g.one, me) + ", " + gd(g.stake);
      return <button key={String(g.id)} type="button" className="chip" aria-pressed={shown} onClick={() => choose(g.id)}>{name + (shown ? " · on the board" : g.state === 0 ? " · waiting" : now > Number(g.deadline) ? " · time is up" : moves(g) ? " · your move" : " · their move")}</button>;
    })}</section>,
    list: { title: "Games", empty: "No games yet. Start the first one.", cards: d.list.filter((g) => g.state !== 3).map((g) => ({ id: String(g.id), title: g.state === 0 ? who(g.one, me) + " wants to play" : who(g.one, me) + " v " + who(g.two, me), value: gd(g.stake * 2n), tag: ["Open", "Playing", "Finished"][g.state], tone: g.state === 0 ? "good" : undefined, note: g.state === 2 ? (none(g.winner) ? "Draw" : who(g.winner, me) + " won") : many(g.moves, "move"),
      acts: [g.state === 0 && !same(g.one, me) && d.yours.length < 6 && { label: "Join for " + gd(g.stake), done: "You’re in. You go first", method: "joinGame", args: () => [g.id, g.stake], spend: g.stake }, g.state === 0 && same(g.one, me) && g.id !== game?.id && { label: "Cancel", done: "Game cancelled", method: "cancelGame", args: () => [g.id] }] })) },
  };
}

export const product: Product<Data> = { address, abi: ZoboDuel8ccaAbi, icon: CircleDot, load, sample, view,
  layout: [["toy",["picture","scene"]],["hand",["next","extra"]],["box",["words","stats","list","how"]]],
  how: [
  "Start a game and choose what each player puts in.",
  "Whoever joins puts in the same and plays first.",
  "Tap a column to drop a disc. Four in a line wins, any direction.",
  "You have a day for each move. Run out of time and the other player can claim the win.",
  "A full board with no winner gives both players their G$ back."
] };
