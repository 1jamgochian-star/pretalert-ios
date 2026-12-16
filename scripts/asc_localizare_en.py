#!/usr/bin/env python3
"""Fisa App Store in engleza (en-US) = copie a celei romanesti (nume, subtitlu, descriere, cuvinte cheie).

De ce (12-16, user „da”): fisa exista doar in „ro”; pagina App Store in engleza (si iPhone-urile setate in engleza)
arata categoria „Shopping” in locul subtitlului. App Info se poate edita doar cu o versiune in lucru, deci
scriptul creeaza versiunea VERSIUNE (implicit 1.4) ca ciorna daca lipseste. NU trimite la recenzie.

  ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8 (env)
  python3 scripts/asc_localizare_en.py [1.4]
"""
import sys

from testflight_distribuie import BUNDLE, cere

STARI_LIVE = {'READY_FOR_DISTRIBUTION', 'READY_FOR_SALE'}
CAMPURI_VERSIUNE = ('description', 'keywords', 'promotionalText', 'supportUrl', 'marketingUrl')


def loc(lista, cod):
    return next((x for x in lista if x['attributes'].get('locale') == cod), None)


def main():
    ver = sys.argv[1].strip() if len(sys.argv) > 1 and sys.argv[1].strip() else '1.4'
    _, d = cere('GET', f'/apps?filter[bundleId]={BUNDLE}')
    app = next(a['id'] for a in d['data'] if a['attributes'].get('bundleId') == BUNDLE)

    _, d = cere('GET', f'/apps/{app}/appStoreVersions?filter[platform]=IOS&filter[versionString]={ver}&limit=1')
    if d.get('data'):
        vid = d['data'][0]['id']
        print('versiune existenta', ver, d['data'][0]['attributes'].get('appStoreState'))
    else:
        cod, r = cere('POST', '/appStoreVersions', {'data': {'type': 'appStoreVersions',
                      'attributes': {'versionString': ver, 'platform': 'IOS'},
                      'relationships': {'app': {'data': {'type': 'apps', 'id': app}}}}})
        print('creez versiunea', ver, cod, r.get('eroare', ''))
        if cod != 201:
            sys.exit('nu pot crea versiunea')
        vid = r['data']['id']

    # App Info: numele + subtitlul
    _, d = cere('GET', f'/apps/{app}/appInfos')
    info = next((i for i in d['data'] if (i['attributes'].get('appStoreState') or i['attributes'].get('state'))
                 not in STARI_LIVE), None)
    if not info:
        sys.exit('niciun App Info editabil')
    _, l = cere('GET', f"/appInfos/{info['id']}/appInfoLocalizations")
    ro, en = loc(l['data'], 'ro'), loc(l['data'], 'en-US')
    if not ro:
        sys.exit('lipseste localizarea ro din App Info')
    attrs = {k: ro['attributes'].get(k) for k in ('name', 'subtitle', 'privacyPolicyUrl') if ro['attributes'].get(k)}
    if en:
        cod, r = cere('PATCH', f"/appInfoLocalizations/{en['id']}",
                      {'data': {'type': 'appInfoLocalizations', 'id': en['id'], 'attributes': attrs}})
    else:
        cod, r = cere('POST', '/appInfoLocalizations', {'data': {'type': 'appInfoLocalizations',
                      'attributes': {'locale': 'en-US', **attrs},
                      'relationships': {'appInfo': {'data': {'type': 'appInfos', 'id': info['id']}}}}})
    print('App Info en-US:', cod, attrs.get('name'), '|', attrs.get('subtitle'), r.get('eroare', ''))
    if cod not in (200, 201):
        sys.exit('App Info en-US a esuat')

    # Versiunea: descriere, cuvinte cheie etc. (din ro-ul versiunii noi)
    _, l = cere('GET', f'/appStoreVersions/{vid}/appStoreVersionLocalizations')
    ro, en = loc(l['data'], 'ro'), loc(l['data'], 'en-US')
    if not ro:
        sys.exit('lipseste localizarea ro pe versiunea ' + ver)
    attrs = {k: ro['attributes'].get(k) for k in CAMPURI_VERSIUNE if ro['attributes'].get(k)}
    if en:
        cod, r = cere('PATCH', f"/appStoreVersionLocalizations/{en['id']}",
                      {'data': {'type': 'appStoreVersionLocalizations', 'id': en['id'], 'attributes': attrs}})
    else:
        cod, r = cere('POST', '/appStoreVersionLocalizations', {'data': {'type': 'appStoreVersionLocalizations',
                      'attributes': {'locale': 'en-US', **attrs},
                      'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}})
    print('Versiune en-US:', cod, sorted(attrs), r.get('eroare', ''))
    if cod not in (200, 201):
        sys.exit('localizarea versiunii en-US a esuat')
    print(f'GATA: fisa en-US pe versiunea {ver} (apare in magazin dupa aprobarea versiunii)')


if __name__ == '__main__':
    main()
