#!/usr/bin/env python3
"""Which features still attach to this build of the app, one line per source file.

    python3 tools/audit-features.py <app.ipa | dump.json | binary...> --tweak tweaks/instagram

The one command for the day an app updates. An `.ipa` is unpacked into a temporary folder, its main
executable and every framework over 20 MB are read (Instagram keeps its model layer in one), and each
`%hook` in the tweak is asked whether the class still declares the method.

Three things `objc-diff.py --check` does not do, each of which once produced a wrong answer:
  * a class that became Swift is matched by its demangled name, as the tweak binds it at run time;
  * a method only counts as the system's if UIKit really answers it (`objc-diff.UIKIT`);
  * a feature is reported by file, so an old signature kept beside a new one is not a broken feature.

"Attaches" is not "works": only a device says that. "Dead" is certain.
It cannot see hooks installed by hand at run time (`method_setImplementation`); for those, the class and
method names written as strings in that file are listed when the app has nothing by that name.
"""
import collections, glob, importlib.util, json, os, re, subprocess, sys, tempfile, zipfile

HERE = os.path.dirname(os.path.abspath(__file__))


def module(name, file):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, file))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


od = module('od', 'objc-diff.py')


def binaries_in(ipa, into):
    with zipfile.ZipFile(ipa) as z:
        names = z.infolist()
        app = next(n.filename.split('/')[1] for n in names if n.filename.startswith('Payload/') and n.filename.count('/') > 1)
        main = 'Payload/%s/%s' % (app, app[:-len('.app')])
        wanted = [n for n in names if n.filename == main or
                  (re.match(r'Payload/[^/]+/Frameworks/([^/]+)\.framework/\1$', n.filename) and n.file_size > 20_000_000)]
        out = []
        for entry in wanted:
            target = os.path.join(into, os.path.basename(entry.filename))
            with z.open(entry) as src, open(target, 'wb') as dst:
                while True:
                    block = src.read(1 << 20)
                    if not block:
                        break
                    dst.write(block)
            out.append(target)
        return out


def classes_of(paths):
    table = {}
    with tempfile.TemporaryDirectory() as work:
        files = []
        for path in paths:
            files.extend(binaries_in(path, work) if path.endswith(('.ipa', '.tipa')) else [path])
        for path in files:
            if path.endswith('.json'):
                dump = path
            else:
                dump = os.path.join(work, os.path.basename(path) + '.json')
                subprocess.run([sys.executable, os.path.join(HERE, 'objc-classes.py'), path, '--dump', dump],
                               check=True, stdout=subprocess.DEVNULL)
            for name, entry in json.load(open(dump))['classes'].items():
                if name not in table:
                    table[name] = entry
                    continue
                base, extra = (entry, table[name]) if table[name].get('category_only') else (table[name], entry)
                base['methods'].update(extra['methods'])
                base['class_methods'].update(extra['class_methods'])
                table[name] = base
    return table


def audit(table, root):
    swift = collections.defaultdict(list)
    for name in table:
        m = re.search(r'(\d+)([A-Za-z_]\w*)$', name) if name.startswith('_Tt') else None
        if m:
            tail = m.group(2)
            for start in range(len(name) - 1, 0, -1):
                short = name[start:]
                if name[:start].endswith(str(len(short))):
                    swift[short].append(name)
                    break

    def resolve(cls):
        for candidate in (cls, od.mangled(cls)):
            if candidate in table:
                return candidate
        return swift[cls][0] if swift.get(cls) else None

    files = collections.defaultdict(list)
    for cls, methods in od.hook_blocks(root):
        target = resolve(cls)
        for sel, symbol, is_new, rel in methods:
            if is_new:
                continue
            # A system class is not the app's to lose (the app's dump only holds the app's own categories on it), a UIKit
            # selector is answered by UIKit however far up it is inherited, and SCI* is a class this project creates.
            if cls.startswith(('NS', 'UI', 'CA', 'WK', 'CT', 'SCI')) or sel in od.UIKIT or sel in od.NSOBJECT:
                status = 'system'
            elif target is None:
                status = 'no such class'
            else:
                kind = 'methods' if symbol == '-' else 'class_methods'
                declared, ancestor = od.declared_on(table, target, kind, sel)
                if declared:
                    status = 'ok'
                elif ancestor and 'GPBMessage' in ancestor:
                    status = 'system'
                else:
                    status = 'no such method'
            files[rel].append((status, cls, symbol + sel))
    return files


KEY = re.compile(r'(?:getBoolPref|SCIPrefEnabled\(|boolForKey):?\s*@"([a-z][a-z0-9_]+)"')


def switches(root, files):
    """{preference key: (hooks that read it and attach, hooks that read it and do not)}.

    A switch is only known to be dead when every hook body that reads it is gone. A key read through a
    macro, a helper or a run-time hook is not seen here at all, and is therefore never called dead.
    """
    state = {(rel, cls, sel): status for rel, rows in files.items() for status, cls, sel in rows}
    read = collections.defaultdict(set)
    elsewhere = set()
    for path in od.source_files(root):
        rel = os.path.relpath(path, root)
        if '/Settings/' in path or '/Localization/' in path:
            continue
        text = open(path, encoding='utf-8', errors='replace').read()
        inside = []
        for block in re.finditer(r'^%hook\s+([\w.]+)(.*?)^%end', text, re.S | re.M):
            cls, body = block.group(1), block.group(2)
            starts = [m.start() for m in re.finditer(r'^\s*(?:%new\([^)]*\)\s*)?[-+]\s*\(', body, re.M)] + [len(body)]
            for a, b in zip(starts, starts[1:]):
                method = body[a:b]
                head = method.split('{', 1)[0]
                symbol = re.search(r'([-+])\s*\(', head).group(1)
                after = head[head.index(')') + 1:]
                parts = re.findall(r'(\w+)\s*:', after)
                selector = ''.join(p + ':' for p in parts) if parts else after.split()[0].strip()
                status = state.get((rel, cls, symbol + selector))
                for key in KEY.findall(method):
                    if status:
                        read[key].add((status in ('ok', 'system'), cls, symbol + selector))
                    else:
                        elsewhere.add(key)
            inside.append(block.span())
        for m in KEY.finditer(text):
            if not any(a <= m.start() < b for a, b in inside):
                elsewhere.add(m.group(1))
    return {key: rows for key, rows in read.items() if key not in elsewhere and not any(alive for alive, _, _ in rows)}


def main():
    if '--tweak' not in sys.argv or len(sys.argv) < 4:
        sys.exit(__doc__)
    at = sys.argv.index('--tweak')
    root = sys.argv[at + 1]
    paths = sys.argv[1:at] + sys.argv[at + 2:]
    files = audit(classes_of(paths), root)

    gone_switches = switches(root, files)
    if gone_switches:
        print('SWITCHES WITH NOTHING LEFT BEHIND THEM on this build:')
        for key, rows in sorted(gone_switches.items()):
            print('  %s' % key)
        print()

    dead, partial, fine = [], [], 0
    for rel, rows in sorted(files.items()):
        gone = [r for r in rows if r[0] not in ('ok', 'system')]
        if not gone:
            fine += 1
        elif len(gone) == len(rows):
            dead.append((rel, gone))
        else:
            partial.append((rel, gone, len(rows) - len(gone)))

    print('%s: %d files attach completely, %d partly, %d not at all\n' % (root, fine, len(partial), len(dead)))
    for title, entries in (('NOT AT ALL', [(r, g, 0) for r, g in dead]), ('PARTLY (check the gone ones are only old signatures)', partial)):
        if not entries:
            continue
        print(title)
        for rel, gone, alive in entries:
            print('  %s  (%d alive, %d gone)' % (rel, alive, len(gone)))
            for status, cls, sel in gone:
                print('      %-15s %s %s' % (status, cls, sel[:100]))
        print()
    sys.exit(1 if dead else 0)


if __name__ == '__main__':
    main()
