from pathlib import Path
import json, shutil, sys
src=Path(sys.argv[1])
out=Path('work/staged')
for f in [*src.glob('*.json'),*(src/'tokenizer-compat').iterdir(),src/'LICENSE']:
    if f.name.endswith('processor_config.json'):
        d=json.loads(f.read_text())
        d.pop('auto_map',None)
        d['processor_class']='Qwen4Processor'
        (out/f.name).write_text(json.dumps(d,indent=2))
    else:
        shutil.copyfile(f,out/f.name)
for f in src.glob('*.safetensors'):
    (out/f.name).symlink_to(f.resolve())
