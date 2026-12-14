import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

const root=path.resolve(import.meta.dirname,'..');
const output=path.join(root,'dist');
fs.rmSync(output,{recursive:true,force:true});
fs.cpSync(path.join(root,'design/mock'),output,{recursive:true});
fs.copyFileSync(path.join(root,'design/spec/USCIS-Tracker-Spec-v0.4.md'),path.join(output,'USCIS-Tracker-Spec-v0.4.md'));
fs.mkdirSync(path.join(output,'third-party'),{recursive:true});
fs.copyFileSync(path.join(root,'third-party/Font-Awesome-LICENSE.txt'),path.join(output,'third-party/Font-Awesome-LICENSE.txt'));
execFileSync('python3',[path.join(root,'scripts/render_spec.py')],{cwd:root,stdio:'inherit'});
console.log('Built design/mock and current specification into dist/.');
