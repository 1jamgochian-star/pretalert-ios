#!/usr/bin/env python3
"""Pune un build pe versiunea din App Store (cea trimisă la recenzie), în locul build-ului vechi.

  ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8 (env) = cheia App Store Connect API
  python3 scripts/asc_build_versiune.py <nr_build> [versiune, implicit 1.0]

Doar schimbă build-ul versiunii — NU trimite la recenzie (Submit for Review rămâne manual).
"""
import sys

from testflight_distribuie import BUNDLE, cere


def main():
    if len(sys.argv) < 2 or not sys.argv[1].strip():
        sys.exit('lipsește numărul build-ului')
    nr = sys.argv[1].strip()
    ver = (sys.argv[2].strip() if len(sys.argv) > 2 and sys.argv[2].strip() else '1.0')
    _, d = cere('GET', f'/apps?filter[bundleId]={BUNDLE}')
    app = next(a['id'] for a in d['data'] if a['attributes'].get('bundleId') == BUNDLE)

    _, d = cere('GET', f'/apps/{app}/appStoreVersions?filter[platform]=IOS&filter[versionString]={ver}'
                       f'&include=build&limit=5')
    if not d.get('data'):
        sys.exit(f'nu există versiunea iOS {ver} în App Store Connect: {d.get("eroare", "")}')
    v = d['data'][0]
    vechi = next((i['attributes']['version'] for i in d.get('included') or [] if i['type'] == 'builds'), None)
    stare = v['attributes'].get('appStoreState') or v['attributes'].get('appVersionState')
    print(f"versiunea {ver}: stare {stare}, build actual {vechi}", flush=True)

    _, d = cere('GET', f'/builds?filter[app]={app}&filter[version]={nr}&limit=1')
    if not d.get('data'):
        sys.exit(f'build-ul {nr} nu există: {d.get("eroare", "")}')
    b = d['data'][0]
    if b['attributes']['processingState'] != 'VALID':
        sys.exit(f"build-ul {nr} e {b['attributes']['processingState']}, nu VALID")
    if vechi == nr:
        print(f'build-ul {nr} e deja pe versiunea {ver}')
        return

    cod, r = cere('PATCH', f"/appStoreVersions/{v['id']}/relationships/build",
                  {'data': {'type': 'builds', 'id': b['id']}})
    print(f'build {vechi} -> {nr}:', cod, r.get('eroare', ''), flush=True)
    if cod != 204:
        sys.exit('schimbarea build-ului a eșuat (vezi mai sus)')
    _, d = cere('GET', f"/appStoreVersions/{v['id']}?include=build")
    acum = next((i['attributes']['version'] for i in d.get('included') or [] if i['type'] == 'builds'), None)
    print(f'verificat: versiunea {ver} are acum build-ul {acum}')
    if acum != nr:
        sys.exit('build-ul nu s-a schimbat')


if __name__ == '__main__':
    main()
