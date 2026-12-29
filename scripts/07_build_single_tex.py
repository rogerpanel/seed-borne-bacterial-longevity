#!/usr/bin/env python3
"""
Build a single-file .tex submission package.

Many journals want one editable source file plus a folder of figure graphics,
not a tree of \\input{} files and a .bib. This script produces exactly that from
the same source the multi-file build uses, so the two cannot diverge:

  <stem>_main.tex     every \\input expanded in place, the bibliography
                      embedded as a thebibliography environment, and each
                      figure replaced by \\includegraphics
  figures/*.pdf       one cropped PDF per figure, compiled from the same
                      TikZ source the multi-file build draws inline

Why the figures are externalised rather than left as TikZ: an editor who opens
the file in Word-adjacent tooling, or a typesetter who runs it through their
own pipeline, will not have pgfplots data files. A PDF is what survives that.
The TikZ source stays in the repository and remains the thing of record.

Usage:
    python3 scripts/07_build_single_tex.py --stem seed
    python3 scripts/07_build_single_tex.py --stem seed --anon
"""
import argparse, os, re, shutil, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
LATEX = os.path.join(ROOT, 'manuscript', 'latex')


def run(cmd, cwd, log):
    with open(log, 'wb') as fh:
        return subprocess.call(cmd, cwd=cwd, stdout=fh, stderr=subprocess.STDOUT)


def filtered_preamble(tmp):
    """The document preamble, minus what a cropped figure must not inherit."""
    src = open(os.path.join(LATEX, 'preamble.tex'), encoding='utf-8').read()
    out = []
    for line in src.split('\n'):
        if re.match(r'\s*\\usepackage\[[^]]*\]\{geometry\}'
                    r'|\s*\\usepackage\{(lineno|setspace)\}', line):
            out.append('% [figure build] removed for the standalone figure: '
                       + line.strip())
        else:
            out.append(line)
    p = os.path.join(tmp, 'figpreamble.tex')
    open(p, 'w', encoding='utf-8').write('\n'.join(out))
    return p


def build_figures(tmp, outdir):
    """Compile every figures/*.tex to a cropped PDF. Returns {stem: pdfname}."""
    figpre = filtered_preamble(tmp)
    os.makedirs(outdir, exist_ok=True)
    made = {}
    names = sorted(f for f in os.listdir(os.path.join(LATEX, 'figures'))
                   if f.endswith('.tex'))
    for fn in names:
        stem = fn[:-4]
        wrapper = (
            '\\newif\\ifanon \\anonfalse\n'
            '\\newif\\ifphytoprovisional \\phytoprovisionalfalse\n'
            '\\documentclass[border=3pt]{standalone}\n'
            f'\\input{{{figpre}}}\n'
            '\\input{data/_status}\n'
            '\\input{data/_values}\n'
            '\\begin{document}\n'
            f'\\input{{figures/{stem}}}\n'
            '\\end{document}\n')
        # Compiled inside the latex directory so that the relative data/ paths
        # the figures read resolve exactly as they do in the normal build.
        job = f'_sf_{stem}'
        src = os.path.join(LATEX, job + '.tex')
        open(src, 'w', encoding='utf-8').write(wrapper)
        log = os.path.join(tmp, job + '.log')
        # Twice: pgfplots needs a second pass to place everything it measured.
        for _ in range(2):
            rc = run(['pdflatex', '-interaction=nonstopmode', '-halt-on-error',
                      job + '.tex'], LATEX, log)
        pdf = os.path.join(LATEX, job + '.pdf')
        if rc != 0 or not os.path.exists(pdf):
            sys.stderr.write(f'FAILED to build {stem}; tail of its log:\n')
            sys.stderr.write(open(log, errors='replace').read()[-1500:])
            sys.exit(1)
        shutil.copy(pdf, os.path.join(outdir, stem + '.pdf'))
        made[stem] = stem + '.pdf'
        for ext in ('.tex', '.pdf', '.aux', '.log', '.out', '.synctex.gz'):
            try:
                os.remove(os.path.join(LATEX, job + ext))
            except OSError:
                pass
        print(f'  figure: {stem}.pdf')
    return made


def expand(path, figs, seen, depth=0):
    """Inline \\input{} recursively; swap figure inputs for \\includegraphics."""
    if depth > 12:
        sys.exit('input nesting too deep: probable cycle')
    text = open(path, encoding='utf-8').read()
    out, i = [], 0
    # Figure 1 is wrapped in \resizebox{\textwidth}{!}{...} in the source; the
    # graphic replaces the whole wrapper, not just its argument.
    text = re.sub(r'\\resizebox\{\\textwidth\}\{!\}\{\s*\\input\{figures/([A-Za-z0-9_\-]+)\}\s*\}',
                  r'\\input{figures/\1}', text)
    for m in re.finditer(r'\\input\{([^}]+)\}', text):
        out.append(text[i:m.start()])
        i = m.end()
        target = m.group(1).strip()
        if target.startswith('figures/'):
            stem = os.path.basename(target)
            if stem not in figs:
                sys.exit(f'no compiled PDF for {target}')
            out.append('\\includegraphics[width=\\textwidth]{figures/%s}' % figs[stem])
            continue
        cand = os.path.join(LATEX, target)
        if not cand.endswith('.tex'):
            cand += '.tex'
        if not os.path.exists(cand):
            sys.exit(f'cannot resolve \\input{{{target}}} -> {cand}')
        real = os.path.realpath(cand)
        if real in seen:
            sys.exit(f'\\input cycle at {target}')
        out.append(f'\n% ---------- begin {target} ----------\n')
        out.append(expand(cand, figs, seen | {real}, depth + 1))
        out.append(f'\n% ---------- end {target} ----------\n')
    out.append(text[i:])
    return ''.join(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--stem', required=True, help='output name, e.g. seed')
    ap.add_argument('--anon', action='store_true')
    ap.add_argument('--out', default=os.path.join(ROOT, 'dist', 'single-file'))
    a = ap.parse_args()

    bbl = os.path.join(LATEX, 'main.bbl')
    if not os.path.exists(bbl):
        sys.exit('main.bbl not found: run the normal latexmk build first so '
                 'the bibliography can be embedded.')

    outdir = a.out
    name = a.stem + ('_main_anonymous' if a.anon else '_main')
    os.makedirs(os.path.join(outdir, 'figures'), exist_ok=True)

    with tempfile.TemporaryDirectory() as tmp:
        print('building figure PDFs ...')
        figs = build_figures(tmp, os.path.join(outdir, 'figures'))

        print('flattening main.tex ...')
        body = expand(os.path.join(LATEX, 'main.tex'), figs,
                      {os.path.realpath(os.path.join(LATEX, 'main.tex'))})

    # The anonymity switch, set in the file rather than left for the reader.
    if a.anon:
        body, n = re.subn(r'(?m)^\\anonfalse.*$',
                          lambda m: '\\anontrue          % anonymous version', body)
        if n != 1:
            sys.exit('could not set the anonymity switch')

        # Setting \anontrue makes the PDF anonymous. It does NOT make the
        # SOURCE anonymous: the \else branch of every \ifanon stays in the
        # file, and a single-file submission ships that file. A reviewer who
        # opens the .tex sees the author block, the repository URL and the
        # archive DOI. Redact them here, in the build, rather than by hand
        # afterwards, because a step done by hand is a step that gets skipped.
        body, n = re.subn(
            r'\\ifanon\s*\n\s*\\author\{\}\s*\n\s*\\date\{\}\s*\n\\else\b.*?\n\\fi\b',
            lambda m: ('\\ifanon\n  \\author{}\n  \\date{}\n\\else\n'
                       '  % Author block removed from the anonymous source.\n'
                       '  \\author{}\n  \\date{}\n\\fi'),
            body, flags=re.S)
        if n != 1:
            sys.exit('anonymous build: could not redact the author block '
                     '(found %d, expected 1)' % n)
        body = re.sub(r'https?://(?:www\.)?github\.com/[^\s},)]*',
                      '[repository URL withheld for anonymous review]', body)
        # Only the Zenodo prefix, so cited works keep their own DOIs.
        body = re.sub(r'https?://(?:dx\.)?doi\.org/10\.5281/zenodo\.[0-9]+',
                      '[archive DOI withheld for anonymous review]', body)
        body = re.sub(r'(?<![0-9.])10\.5281/zenodo\.[0-9]+',
                      '[archive DOI withheld for anonymous review]', body)
        for bad in ('Niambe', 'Kohol', 'obedkohol', 'RUDN', 'Friendship',
                    'Institute of Environmental Engineering'):
            if bad in body:
                sys.exit('anonymous build: %r survived redaction' % bad)


    # Embed the bibliography: a single-file submission cannot carry a .bib.
    bibtext = open(bbl, encoding='utf-8').read()
    # A bibliography is almost entirely backslashes, so it must be substituted
    # in through a function: as a plain replacement string, re would read
    # sequences like \p as escapes and refuse the whole thing.
    repl = ('% ---------- bibliography, embedded from main.bbl ----------\n'
            + bibtext.rstrip() + '\n')
    body, n = re.subn(r'(?m)^\\bibliography\{[^}]*\}\s*$', lambda m: repl, body)
    if n != 1:
        sys.exit(f'expected one \\bibliography command, found {n}')

    # Built by joining rather than %-formatting: the text is mostly LaTeX
    # comment markers, and every one of them is a format specifier.
    bar = '% ' + '=' * 74
    header = '\n'.join([
        bar,
        '%  SINGLE-FILE SUBMISSION SOURCE',
        '%',
        '%  Generated by scripts/07_build_single_tex.py from the multi-file source.',
        '%  Do not edit this as if it were the master: it is not. The master is',
        '%  manuscript/latex/, and regenerating overwrites whatever is here.',
        '%',
        '%  Every \\input is expanded in place, the bibliography is embedded as a',
        '%  thebibliography environment, and each figure is drawn from figures/*.pdf',
        '%  rather than from TikZ. The TikZ source remains in the repository.',
        '%',
        '%  BUILD:  pdflatex ' + name + '.tex   (twice; no bibtex pass needed)',
        bar, '', ''])

    target = os.path.join(outdir, name + '.tex')
    open(target, 'w', encoding='utf-8').write(header + body)

    nin = len(re.findall(r'\\input\{', body))
    print(f'\nwrote {target}')
    print(f'  {len(body.splitlines())} lines, {len(figs)} figures, '
          f'{nin} unexpanded \\input commands remaining')
    if nin:
        sys.exit('FAILED: unexpanded \\input commands remain; the file is not '
                 'self-contained.')


if __name__ == '__main__':
    main()
