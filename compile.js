const solc = require('solc');
const fs = require('fs');
const src = fs.readFileSync('CallBoard.sol', 'utf8');
const input = {
  language: 'Solidity',
  sources: { 'CallBoard.sol': { content: src } },
  settings: { optimizer: { enabled: true, runs: 200 }, outputSelection: { '*': { '*': ['abi', 'evm.bytecode'] } } },
};
const out = JSON.parse(solc.compile(JSON.stringify(input)));
if (out.errors) {
  for (const e of out.errors) console.log(e.severity + ':', e.formattedMessage);
  if (out.errors.some(e => e.severity === 'error')) process.exit(1);
}
const c = out.contracts['CallBoard.sol']['AgentCallBoard'];
fs.writeFileSync('CallBoard.abi.json', JSON.stringify(c.abi, null, 2));
fs.writeFileSync('CallBoard.bytecode.txt', '0x' + c.evm.bytecode.object);
console.log('compiled OK, bytecode bytes:', c.evm.bytecode.object.length / 2);
