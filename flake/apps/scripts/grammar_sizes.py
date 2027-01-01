def grammar_sizes(pack_dir, store, run_command):
    grammars = {}
    for parser in sorted(pack_dir.glob("*/parser/*")):
        if parser.suffix not in {".so", ".wasm"}:
            continue
        # A plugin or grammar bundle can link many different store outputs.
        target = parser.resolve(strict=True).relative_to(store)
        grammars[parser.stem] = str(store / target.parts[0])

    if not grammars:
        return []

    paths = sorted(set(grammars.values()))
    output = run_command(["nix", "path-info", "-S", *paths])
    sizes = dict(line.split() for line in output.splitlines())
    return [(name, int(sizes[path])) for name, path in grammars.items()]
