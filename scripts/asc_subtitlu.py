#!/usr/bin/env python3
"""Pune subtitlul (≤30 caractere, sub numele din App Store) pe toate localizările App Info editabile.

  ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8 (env) = cheia App Store Connect API
  python3 scripts/asc_subtitlu.py "Alerte preț, reduceri reale"

App Info-ul live (READY_FOR_DISTRIBUTION) nu se poate edita: subtitlul ajunge în magazin odată cu
următoarea versiune aprobată. NU trimite la recenzie.
"""
import sys

from testflight_distribuie import BUNDLE, cere

STARI_LIVE = {'READY_FOR_DISTRIBUTION', 'READY_FOR_SALE'}


def main():
    sub = sys.argv[1].strip() if len(sys.argv) > 1 else ''
    if not sub or len(sub) > 30:
        sys.exit(f'subtitlul trebuie sa aiba 1–30 caractere (are {len(sub)})')

    _, d = cere('GET', f'/apps?filter[bundleId]={BUNDLE}')
    app = next(a['id'] for a in d['data'] if a['attributes'].get('bundleId') == BUNDLE)
    _, d = cere('GET', f'/apps/{app}/appStoreVersions?filter[platform]=IOS&limit=5')
    for v in d.get('data', []):
        print('versiune', v['attributes']['versionString'], v['attributes'].get('appStoreState'), flush=True)

    _, d = cere('GET', f'/apps/{app}/appInfos')
    scrise = 0
    for info in d.get('data', []):
        stare = info['attributes'].get('appStoreState') or info['attributes'].get('state')
        _, loc = cere('GET', f"/appInfos/{info['id']}/appInfoLocalizations")
        for l in loc.get('data', []):
            a = l['attributes']
            print(f"appInfo {stare} | {a.get('locale')} | nume={a.get('name')!r} subtitlu={a.get('subtitle')!r}", flush=True)
            if stare in STARI_LIVE:
                continue
            cod, r = cere('PATCH', f"/appInfoLocalizations/{l['id']}",
                          {'data': {'type': 'appInfoLocalizations', 'id': l['id'], 'attributes': {'subtitle': sub}}})
            print('  PATCH subtitlu:', cod, r.get('eroare', ''), flush=True)
            scrise += cod == 200
    if not scrise:
        sys.exit('niciun App Info editabil — trebuie creata intai o versiune noua in App Store Connect')
    print(f'GATA: subtitlu {sub!r} pe {scrise} localizari (apare in magazin la urmatoarea versiune aprobata)')


if __name__ == '__main__':
    main()
