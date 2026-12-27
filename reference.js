// Independent software analysis: direct convolution and ideal frequency response.
const fs=require('node:fs'), assert=require('node:assert/strict');
const coeff=[1024,3072,6144,6144,6144,6144,3072,1024];
const q=x=>Math.max(-32768,Math.min(32767,Math.floor(x/32768)));
function fir(samples,c=coeff){return samples.map((_,i)=>q(c.reduce((s,h,j)=>s+h*(samples[i-j]??0),0)))}
assert.equal(coeff.reduce((a,b)=>a+b,0),32768);
assert.deepEqual(fir([32767,0,0,0,0,0,0,0]),coeff.map(x=>q(32767*x)));
assert.equal(fir(Array(12).fill(32767)).at(-1),32767);
assert.equal(fir(Array(12).fill(-32768)).at(-1),-32768);
assert.equal(fir(Array(12).fill(32767),Array(8).fill(16384)).at(-1),32767);
assert.equal(fir(Array(12).fill(-32768),Array(8).fill(16384)).at(-1),-32768);
const response=Array.from({length:129},(_,i)=>{
 const f=i/256, w=2*Math.PI*f;
 const re=coeff.reduce((s,h,j)=>s+h/32768*Math.cos(w*j),0);
 const im=coeff.reduce((s,h,j)=>s-h/32768*Math.sin(w*j),0);
 return {normalizedFrequency:f,magnitude:Math.hypot(re,im),db:20*Math.log10(Math.max(1e-12,Math.hypot(re,im)))};
});
assert.ok(response.at(-1).magnitude<1e-12);
const halfPower=response.find(p=>p.magnitude<=Math.SQRT1_2);
fs.writeFileSync('frequency-response.csv','normalized_frequency_cycles_per_sample,magnitude,db\n'+response.map(p=>[p.normalizedFrequency,p.magnitude,p.db].join(',')).join('\n')+'\n');
console.log('PASS: 7 independent reference assertions');
console.log(JSON.stringify({taps:8,coefficientSum:32768,dcGain:1,firstHalfPowerGridPoint:halfPower.normalizedFrequency,nyquistMagnitude:response.at(-1).magnitude,linearPhaseGroupDelaySamples:3.5,referenceOnly:true},null,2));

