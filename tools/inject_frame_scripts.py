"""Inject FLA frame scripts into scratch copies of their classes, the way Animate compiles them.

Animate compiles timeline code into the class that owns the timeline:
  - main timeline       -> document class (PublishSettings <DocumentClass>)
  - library symbol      -> its linkage class (linkageClassName), if that class has an .as file
Top-level `function` declarations become methods of the class (so frame 4 can call a function declared on frame 3),
the remaining statements become one method per frame, and `import` lines join the class's imports.

Usage: python inject_frame_scripts.py <OctaHero.fla> <scratch src dir>
"""
import html
import os
import re
import subprocess
import sys
import zipfile


def read_fla(fla):
    """Return {name: text} for the XML files we need. Animate's zips have a slightly off central directory;
    fall back to `unzip -p` if Python's zipfile refuses them."""
    def wanted(n):
        return n in ('DOMDocument.xml', 'PublishSettings.xml') or (n.startswith('LIBRARY/') and n.endswith('.xml'))
    try:
        with zipfile.ZipFile(fla) as z:
            return {n: z.read(n).decode('utf-8') for n in z.namelist() if wanted(n)}
    except zipfile.BadZipFile:
        names = subprocess.run(['unzip', '-Z1', fla], capture_output=True, text=True).stdout.splitlines()
        return {n: subprocess.run(['unzip', '-p', fla, n], capture_output=True).stdout.decode('utf-8')
                for n in names if wanted(n)}


def frame_scripts(xml):
    """[(frame index, script)] for every scripted frame of the timeline's layers, in frame order."""
    out = []
    for m in re.finditer(r'<DOMFrame\s+index="(\d+)"[^>]*>(.*?)</DOMFrame>', xml, re.S):
        s = re.search(r'<script><!\[CDATA\[(.*?)\]\]></script>', m.group(2), re.S)
        if s:
            out.append((int(m.group(1)), s.group(1)))
    return sorted(out)


def strip_comments(code):
    code = re.sub(r'/\*.*?\*/', '', code, flags=re.S)
    return re.sub(r'//[^\n]*', '', code)


def split_script(code):
    """-> (imports, function declarations, remaining statements)."""
    code = strip_comments(code)
    imports = re.findall(r'^\s*import\s+[\w.*]+\s*;?', code, re.M)
    code = re.sub(r'^\s*import\s+[\w.*]+\s*;?', '', code, flags=re.M)

    funcs, rest, i = [], [], 0
    for m in re.finditer(r'\bfunction\s+\w+\s*\(', code):
        if m.start() < i:
            continue  # nested inside a function we already took
        brace = code.index('{', m.end())
        depth, j = 0, brace
        while True:
            if code[j] == '{':
                depth += 1
            elif code[j] == '}':
                depth -= 1
                if depth == 0:
                    break
            j += 1
        rest.append(code[i:m.start()])
        funcs.append(code[m.start():j + 1])
        i = j + 1
    rest.append(code[i:])
    return [s.strip() for s in imports], funcs, ''.join(rest)


def inject(as_file, label, scripts):
    src = open(as_file, encoding='utf-8-sig').read()
    imports, members = [], []
    for k, (index, script) in enumerate(scripts):
        imp, funcs, body = split_script(html.unescape(script))
        imports += imp
        members += ['public ' + f for f in funcs]  # Animate emits frame functions as public methods
        # k keeps names unique when several layers have a script on the same frame
        members.append('public function __%s_frame%d_%d():void {\n%s\n}' % (label, index + 1, k, body))

    src, n = re.subn(r'(package\s*\{)', lambda m: m.group(1) + '\n' + '\n'.join(imports) + '\n', src, count=1)
    assert n == 1, 'package block not found in ' + as_file
    # Insert members before the class's closing brace (the second-to-last "}" in the file: class, then package).
    close = src.rstrip().rfind('}')
    close = src.rfind('}', 0, close)
    src = src[:close] + '\n// ---- frame scripts from FLA (%s) ----\n' % label + '\n'.join(members) + '\n' + src[close:]
    open(as_file, 'w', encoding='utf-8').write(src)


def main(fla, src_dir):
    files = read_fla(fla)
    doc_class = re.search(r'<DocumentClass>([^<]+)', files['PublishSettings.xml']).group(1).strip()
    targets = [(doc_class, 'main timeline', frame_scripts(files['DOMDocument.xml']))]

    for name, xml in files.items():
        if not name.startswith('LIBRARY/'):
            continue
        cls = re.search(r'linkageClassName="([^"]+)"', xml)
        scripts = frame_scripts(xml)
        if cls and scripts and os.path.exists(os.path.join(src_dir, cls.group(1) + '.as')):
            targets.append((cls.group(1), name[len('LIBRARY/'):-len('.xml')], scripts))

    for cls, label, scripts in targets:
        if scripts:
            inject(os.path.join(src_dir, cls + '.as'), re.sub(r'\W', '_', label), scripts)
            print('frame scripts: %d frame(s) of %s -> %s' % (len(scripts), label, cls))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
