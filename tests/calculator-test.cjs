const fs = require("node:fs"), vm = require("node:vm"), assert = require("node:assert/strict");
const path = require("node:path");
const source=fs.readFileSync(path.join(__dirname,"../components/Calculator.js"), "utf8").replace(/^\.pragma library\s*/, "");
const context=vm.createContext({});
vm.runInContext(source,context);
const good = {
    "2+3*4":"14", "(2+3)*4":"20", "2^3^2":"512", "-2^2":"-4", "2^-2":"0.25",
    ".5 + 1.25":"1.75", "1.2e3+3":"1203", "6.02e23":"6.02e+23", "0.1+0.2":"0.3",
    "sqrt(81)+2":"11", "π*2":"6.28318530718", "2 × 3 ÷ 4":"1.5", "7%4":"3",
    "2--3":"5", "-0":"0", "+2":"2", " 3.  ":"3", "(1+sqrt(4))^2":"9", "e^0":"1"
};
for (const [query, wanted] of Object.entries(good)) {
    const got=context.calculate(query);
    assert(got.ok,query+": "+got.error);
    assert.equal(got.value,wanted,query);
}
const bad=["","1/0","5%0","sqrt(-1)","2**3","alert(1)","constructor","1;2","(1+2","1+","2^1024","2 e","1e999",
    "(".repeat(33)+"1"+")".repeat(33),"1+".repeat(130)+"1"];
for(const query of bad) assert(!context.calculate(query).ok,"should reject "+query);
console.log("Calculator:",Object.keys(good).length+bad.length,"tests passed");
