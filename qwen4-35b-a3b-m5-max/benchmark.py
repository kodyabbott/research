import os
os.environ['HF_HUB_OFFLINE']='1'
from pathlib import Path
import time, json, csv, sys
import mlx.core as mx
from mlx_vlm import load,generate
from mlx_vlm.prompt_utils import apply_chat_template
base=Path(__file__).resolve().parent
start=time.perf_counter()
model,processor=load(str(base/'Qwen4-35B-A3B-MLX-8bit'),trust_remote_code=False)
mx.synchronize()
print(mx.device_info(),'load seconds',time.perf_counter()-start)
suffix='Write a detailed Python tutorial with 25 numbered examples of using the standard library for file processing. Include code, edge cases and tests for every example. Start with example 1 and continue until all 25 are complete.'
words=('The project stores daily records in a local directory. Each input file contains a date, a category and a decimal amount. Validate each row before aggregating the totals. Preserve the source files and report rejected rows. '*300)
def format_prompt(n):
    return apply_chat_template(processor,model.config,words[:n]+'\n'+suffix,num_images=0,reasoning_effort='off',enable_thinking=False)
def sized(target):
    lo,hi=0,len(words)
    while lo<hi:
        mid=(lo+hi)//2
        if len(processor.tokenizer.encode(format_prompt(mid)))<target:lo=mid+1
        else:hi=mid
    return format_prompt(lo)
prompts={i:sized(i) for i in [128,2048,8192]}
with open(sys.argv[1],'x',newline='') as f:
    writer=csv.writer(f)
    writer.writerow(['run','prompt_tokens','generated_tokens','prefill_tok_s','decode_tok_s','wall_seconds','peak_GB'])
    for rep,length,cap in [('warmup',128,64)]+[(r,n,512) for r in [1,2,3] for n in prompts]+[('sustained',128,2048)]:
        mx.synchronize()
        mx.reset_peak_memory()
        t=time.perf_counter()
        result=generate(model,processor,prompt=prompts[length],temperature=0.0,max_tokens=cap,verbose=False)
        mx.synchronize()
        row=[rep,result.prompt_tokens,result.generation_tokens,round(result.prompt_tps,2),round(result.generation_tps,2),round(time.perf_counter()-t,3),round(mx.get_peak_memory()/1e9,3)]
        print(row,repr(result.text[:65]),repr(result.text[-50:]))
        writer.writerow(row)
        f.flush()
