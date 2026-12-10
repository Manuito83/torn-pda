// Project imports:
import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/userscript_model.dart';
import 'package:torn_pda/utils/js_snippets/city_map_snippets.dart';
import 'package:torn_pda/utils/js_snippets/js_faction_fold.dart';
import 'package:torn_pda/utils/js_snippets/js_quick_items.dart';

// JS snippet that ships compiled, but a newer version from RC can replace it at runtime
class RemoteSnippet {
  final String id;
  final String version;
  final String Function() buildBase;

  const RemoteSnippet({required this.id, required this.version, required this.buildBase});
}

class _Override {
  final String version;
  final String js;
  const _Override(this.version, this.js);
}

// Things to avoid (so that it works when pasted into RC):
//   - no backticks / template strings
//       bad:  addStyle(`.x{color:red}`)
//       ok:   addStyle('.x{color:red}')
//   - no backslashes (so /\d/ style regex is out, but new RegExp('[0-9]') is fine)
//       bad:  url.match(/city_items\/(\d+)\//)[1]
//       ok:   url.match(new RegExp('city_items/([0-9]+)/'))[1]
//       ok:   url.substring(url.indexOf('city_items/') + 11).split('/')[0]
class RemoteSnippets {
  RemoteSnippets._();

  static const String cityItemsHighlight = 'city_items_highlight';
  static const String cityMapEarlyHide = 'city_map_early_hide';
  static const String cityMapClean = 'city_map_clean';
  static const String cityMapData = 'city_map_data';
  static const String cityItemPick = 'city_item_pick';
  static const String cityMapPause = 'city_map_pause';
  static const String cityMapHole = 'city_map_hole';
  static const String cityMapRect = 'city_map_rect';
  static const String cityMapFocus = 'city_map_focus';
  static const String cityShopsMax = 'city_shops_max';
  static const String cityShopsPurchase = 'city_shops_purchase';
  static const String travelRemovePlane = 'travel_remove_plane';
  static const String travelBuyMax = 'travel_buy_max';
  static const String travelBasket = 'travel_basket';
  static const String barsDoubleClick = 'bars_double_click';
  static const String factionDescriptionFold = 'faction_description_fold';
  static const String pdaApi = 'pda_api';
  static const String quickItemsRun = 'quick_items_run';
  static const String quickItemsPicker = 'quick_items_picker';
  static const String quickItemsMassCheck = 'quick_items_mass_check';
  static const String quickItemsLoadout = 'quick_items_loadout';
  static const String profileImagesHttps = 'profile_images_https';

  static final Map<String, RemoteSnippet> _registry = {
    pdaApi: const RemoteSnippet(id: pdaApi, version: '1.0.2', buildBase: _pdaApiBaseJS),
    cityItemsHighlight: const RemoteSnippet(
      id: cityItemsHighlight,
      version: '1.0.0',
      buildBase: _cityItemsHighlightBaseJS,
    ),
    cityMapEarlyHide: const RemoteSnippet(id: cityMapEarlyHide, version: '1.0.0', buildBase: cityMapEarlyHideBaseJS),
    cityMapClean: const RemoteSnippet(id: cityMapClean, version: '1.0.0', buildBase: cityMapCleanBaseJS),
    cityMapData: const RemoteSnippet(id: cityMapData, version: '1.0.0', buildBase: cityMapDataBaseJS),
    cityItemPick: const RemoteSnippet(id: cityItemPick, version: '1.0.0', buildBase: cityItemPickBaseJS),
    cityMapPause: const RemoteSnippet(id: cityMapPause, version: '1.0.0', buildBase: cityMapPauseBaseJS),
    cityMapHole: const RemoteSnippet(id: cityMapHole, version: '1.0.0', buildBase: cityMapHoleBaseJS),
    cityMapRect: const RemoteSnippet(id: cityMapRect, version: '1.0.0', buildBase: cityMapRectBaseJS),
    cityMapFocus: const RemoteSnippet(id: cityMapFocus, version: '1.0.0', buildBase: cityMapFocusBaseJS),
    cityShopsMax: const RemoteSnippet(id: cityShopsMax, version: '1.0.1', buildBase: _cityShopsMaxBaseJS),
    cityShopsPurchase: const RemoteSnippet(
      id: cityShopsPurchase,
      version: '1.0.0',
      buildBase: _cityShopsPurchaseBaseJS,
    ),
    travelRemovePlane: const RemoteSnippet(
      id: travelRemovePlane,
      version: '1.0.0',
      buildBase: _travelRemovePlaneBaseJS,
    ),
    travelBuyMax: const RemoteSnippet(id: travelBuyMax, version: '1.0.3', buildBase: _travelBuyMaxBaseJS),
    travelBasket: const RemoteSnippet(id: travelBasket, version: '1.0.0', buildBase: _travelBasketBaseJS),
    barsDoubleClick: const RemoteSnippet(id: barsDoubleClick, version: '1.0.2', buildBase: _barsDoubleClickBaseJS),
    factionDescriptionFold: const RemoteSnippet(
      id: factionDescriptionFold,
      version: '1.0.0',
      buildBase: factionDescriptionFoldBaseJS,
    ),
    quickItemsRun: const RemoteSnippet(id: quickItemsRun, version: '1.0.1', buildBase: quickItemsRunBaseJS),
    quickItemsPicker: const RemoteSnippet(id: quickItemsPicker, version: '1.0.1', buildBase: quickItemsPickerBaseJS),
    quickItemsMassCheck: const RemoteSnippet(
      id: quickItemsMassCheck,
      version: '1.0.1',
      buildBase: quickItemsMassCheckBaseJS,
    ),
    quickItemsLoadout: const RemoteSnippet(id: quickItemsLoadout, version: '1.0.1', buildBase: quickItemsLoadoutBaseJS),
    profileImagesHttps: const RemoteSnippet(
      id: profileImagesHttps,
      version: '1.0.0',
      buildBase: _profileImagesHttpsBaseJS,
    ),
  };

  static final Map<String, _Override> _overrides = {};

  // Registered ids; drawer reads snippet_<id>_js + snippet_<id>_version for each
  static Iterable<String> get ids => _registry.keys;

  // Store a per-snippet override; empty js or version clears it
  static void setOverride(String id, String version, String js) {
    if (version.trim().isEmpty || js.trim().isEmpty) {
      _overrides.remove(id);
    } else {
      _overrides[id] = _Override(version.trim(), js);
    }
  }

  // Override JS if it's newer than the base, else the compiled base
  static String resolve(String id) {
    final base = _registry[id];
    if (base == null) return '';
    if (usingOverride(id)) return _overrides[id]!.js;
    return base.buildBase();
  }

  // Is the RC override (not the base) the one in use for id
  static bool usingOverride(String id) {
    final base = _registry[id];
    if (base == null) return false;
    final over = _overrides[id];
    return over != null && over.js.isNotEmpty && UserScriptModel.isNewerVersion(over.version, base.version);
  }

  // pda_api with or without the early ready check
  static String resolvePdaApi({required bool early}) =>
      usingOverride(pdaApi) ? _overrides[pdaApi]!.js : _pdaApiBaseJS(early: early);

  // pda_api base
  // RC keys: snippet_pda_api_js + snippet_pda_api_version
  static String _pdaApiBaseJS({bool early = true}) {
    final String wait = early
        ? '''
            var ready = false;
            var done = function() { ready = true; resolve(); };
            window.addEventListener('flutterInAppWebViewPlatformReady', done);
            // Ask the app before the ready event
            var tries = 0;
            (function ping() {
              if (ready) return;
              var b = window.flutter_inappwebview;
              if (b && typeof b.callHandler === 'function') {
                b.callHandler('PDA_handlersReady').then(function(r) { if (r === true) done(); }, function() {});
              } else if (++tries < 100) {
                setTimeout(ping, 10);
              }
            })();'''
        : '''
            window.addEventListener('flutterInAppWebViewPlatformReady', resolve);''';
    return '''
      (function() {
        if (typeof window.__PDA_platformReadyPromise === 'undefined') {
          window.__PDA_platformReadyPromise = new Promise(function(resolve) {
            if (window.flutter_inappwebview && window.flutter_inappwebview._platformReady) return resolve();
$wait
          });
        }

        // Identical calls within 2s share one request
        window.__pdaHttpPending = window.__pdaHttpPending || {};
        var bodyKey = function(body) {
          return typeof body === 'string' ? body : JSON.stringify(body);
        };
        var copyOf = function(p) {
          return p.then(function(r) { return r && typeof r === 'object' ? Object.assign({}, r) : r; });
        };
        var sendOrShare = function(stamps, kind, key, fullKey, run) {
          var pending = window.__pdaHttpPending;
          var id = kind + ' ' + fullKey;
          var now = Date.now();
          if (stamps[key] && (now - stamps[key] < 2000)) {
            if (!pending[id]) return;
            return copyOf(pending[id]);
          }
          stamps[key] = now;
          var p = run();
          pending[id] = p;
          setTimeout(function() { if (pending[id] === p) delete pending[id]; }, 2000);
          return copyOf(p);
        };

        window.loadedPdaApiGetUrls = window.loadedPdaApiGetUrls || {};
        window.PDA_httpGet = async function(url, headers) {
          headers = headers || {};
          var fullKey = url + '+' + JSON.stringify(headers);
          return sendOrShare(window.loadedPdaApiGetUrls, 'GET', url, fullKey, async function() {
            await window.__PDA_platformReadyPromise;
            return window.flutter_inappwebview.callHandler('PDA_httpGet', url, headers);
          });
        };

        window.loadedPdaApiPostUrls = window.loadedPdaApiPostUrls || {};
        window.PDA_httpPost = async function(url, headers, body) {
          var key = url + '+' + JSON.stringify(headers) + '+' + body;
          var fullKey = url + '+' + JSON.stringify(headers) + '+' + bodyKey(body);
          return sendOrShare(window.loadedPdaApiPostUrls, 'POST', key, fullKey, async function() {
            await window.__PDA_platformReadyPromise;
            return window.flutter_inappwebview.callHandler('PDA_httpPost', url, headers, body);
          });
        };

        window.loadedPdaApiPutUrls = window.loadedPdaApiPutUrls || {};
        window.PDA_httpPut = async function(url, headers, body) {
          var key = url + '+' + JSON.stringify(headers) + '+' + body;
          var fullKey = url + '+' + JSON.stringify(headers) + '+' + bodyKey(body);
          return sendOrShare(window.loadedPdaApiPutUrls, 'PUT', key, fullKey, async function() {
            await window.__PDA_platformReadyPromise;
            return window.flutter_inappwebview.callHandler('PDA_httpPut', url, headers, body);
          });
        };

        window.loadedPdaApiDeleteUrls = window.loadedPdaApiDeleteUrls || {};
        window.PDA_httpDelete = async function(url, headers) {
          headers = headers || {};
          var key = url + '+' + JSON.stringify(headers);
          return sendOrShare(window.loadedPdaApiDeleteUrls, 'DELETE', key, key, async function() {
            await window.__PDA_platformReadyPromise;
            return window.flutter_inappwebview.callHandler('PDA_httpDelete', url, headers);
          });
        };

        window.loadedPdaApiPatchUrls = window.loadedPdaApiPatchUrls || {};
        window.PDA_httpPatch = async function(url, headers, body) {
          var key = url + '+' + JSON.stringify(headers) + '+' + body;
          var fullKey = url + '+' + JSON.stringify(headers) + '+' + bodyKey(body);
          return sendOrShare(window.loadedPdaApiPatchUrls, 'PATCH', key, fullKey, async function() {
            await window.__PDA_platformReadyPromise;
            return window.flutter_inappwebview.callHandler('PDA_httpPatch', url, headers, body);
          });
        };

        // Per-script native storage
        window.__pdaStorageFactory = window.__pdaStorageFactory || function(sid) {
          var call = async function(method, payload, fallback) {
            await window.__PDA_platformReadyPromise;
            // The bridge is absent in some frames (cross-origin subframes)
            if (!window.flutter_inappwebview || typeof window.flutter_inappwebview.callHandler !== 'function') {
              return fallback;
            }
            var r = await window.flutter_inappwebview.callHandler('PDA_storage', sid, method, payload || {});
            if (r && r.ok === false) {
              var e = new Error(r.error || 'PDA_storage error');
              e.code = r.error; e.used = r.used; e.quota = r.quota;
              throw e;
            }
            return r ? r.value : undefined;
          };
          return {
            get: function(key, def) { return call('get', { key: key, def: def }, def); },
            set: function(key, value) { return call('set', { key: key, value: value }); },
            delete: function(key) { return call('delete', { key: key }); },
            list: function() { return call('list', {}, []); },
            loadAll: function() { return call('loadAll', {}, {}); },
            getMany: function(keys) { return call('getMany', { keys: keys }, {}); },
            setMany: function(obj) { return call('setMany', { obj: obj }); },
            usage: function() { return call('usage', {}, { used: 0, quota: 0 }); }
          };
        };
      })();
    ''';
  }

  // city_items_highlight base
  // RC keys: snippet_city_items_highlight_js + snippet_city_items_highlight_version
  static String _cityItemsHighlightBaseJS() {
    return '''
      (function() {
        function addStyle(css) {
          let s = document.getElementById('pda-cityitem-style');
          if (!s) { s = document.createElement('style'); s.id = 'pda-cityitem-style'; document.head.append(s); }
          s.textContent = css;
        }

        function getMap() {
          try {
            if (window.torn && window.torn.map && window.torn.map.lmap) return window.torn.map.lmap;
          } catch (e) {}
          return null;
        }

        // City items are the canvas markers whose icon points at /city_items/<id>/
        function collectItems(map) {
          const out = [];
          try {
            map.eachLayer(function(l) {
              try {
                const o = l.options;
                if (o && o.iconUrls && o.iconUrls[0] && typeof l.getLatLng === 'function') {
                  const u = String(o.iconUrls[0]);
                  const idx = u.indexOf('city_items/');
                  if (idx > -1) {
                    const id = u.substring(idx + 11).split('/')[0];
                    if (id && !isNaN(Number(id))) out.push({ marker: l, latlng: l.getLatLng(), id: id });
                  }
                }
              } catch (e) {}
            });
          } catch (e) {}
          return out;
        }

        function buildHighlights() {
          const map = getMap();
          if (!map || typeof L === 'undefined') return;

          const items = collectItems(map);
          const ids = items.map(function(it) { return it.id; });
          window._pdaCityItemIds = ids; // stashed for the return value below

          if (!window._pdaHighlightLayer) {
            window._pdaHighlightLayer = L.layerGroup().addTo(map);
          }
          const layer = window._pdaHighlightLayer;

          // Hidden via the widget toggle
          if (window._pdaCityHighlightHidden) { layer.clearLayers(); window._pdaCityItemSig = null; return; }

          // Only rebuild the rings when the set of items actually changed
          const sig = ids.join(',');
          if (sig === window._pdaCityItemSig) return;
          window._pdaCityItemSig = sig;
          layer.clearLayers();

          const SIZE = 40;
          for (let i = 0; i < items.length; i++) {
            try {
              const icon = L.divIcon({
                className: '',
                html: '<img class="pdaCityItemBig" src="/images/items/' + items[i].id + '/large.png">',
                iconSize: [SIZE, SIZE],
                iconAnchor: [SIZE / 2, SIZE / 2]
              });

              // Interactive so the whole 40px is clickable
              const canvasMarker = items[i].marker;
              L.marker(items[i].latlng, { icon: icon, interactive: true, keyboard: false, bubblingMouseEvents: false })
                .on('click', function() { try { canvasMarker.fire('click'); } catch (e) {} })
                .addTo(layer);
            } catch (e) {}
          }
        }

        // Exposed so the city widget show/hide button can toggle the overlay
        window._pdaSetCityHighlightHidden = function(hidden) {
          window._pdaCityHighlightHidden = !!hidden;
          window._pdaCityItemSig = null;
          buildHighlights();
        };

        addStyle('.pdaCityItemBig{box-sizing:border-box !important;display:block !important;width:40px !important;height:40px !important;object-fit:contain;border:3px dashed rgb(21 101 255);border-radius:50% !important;background:rgb(206 202 184 / 77%);box-shadow:0 0 6px 2px rgb(21 101 255 / 55%);padding:3px;cursor:pointer}');

        // Only start highlighting once the map is ready
        if (getMap() && typeof L !== 'undefined') {
          buildHighlights();
          if (window._pdaHlInterval) clearInterval(window._pdaHlInterval);
          window._pdaHlInterval = setInterval(buildHighlights, 2500);
        }

        // Single return for Flutter: the item ids, or NOT_READY while the map is still loading
        try {
          if (!(window.torn && window.torn.map && window.torn.map.lmap)) return "NOT_READY";
          return JSON.stringify(window._pdaCityItemIds || []);
        } catch (e) {
          return "NOT_READY";
        }
      })();
    ''';
  }

  // city_shops_purchase base: reports each buyShopItem response to PDA_cityShopPurchase
  // RC keys: snippet_city_shops_purchase_js + snippet_city_shops_purchase_version
  static String _cityShopsPurchaseBaseJS() {
    return r'''
    (function() {
      if (window.__pdaCityShopPurchaseHook) return;
      window.__pdaCityShopPurchaseHook = true;
      var oOpen = XMLHttpRequest.prototype.open;
      var oSend = XMLHttpRequest.prototype.send;
      XMLHttpRequest.prototype.open = function(method, url) {
        this.__pdaUrl = String(url);
        return oOpen.apply(this, arguments);
      };
      XMLHttpRequest.prototype.send = function(body) {
        var xhr = this;
        try {
          var url = xhr.__pdaUrl || '';
          if (url.indexOf('shops.php') >= 0 && typeof body === 'string' && ('&' + body + '&').indexOf('&step=buyShopItem&') >= 0) {
            var params = new URLSearchParams(body);
            xhr.addEventListener('loadend', function() {
              try {
                var r = JSON.parse(xhr.responseText);
                window.flutter_inappwebview.callHandler('PDA_cityShopPurchase', {
                  success: !!r.success,
                  text: String(r.text || '').slice(0, 200),
                  itemId: params.get('ID'),
                  shopId: params.get('shoparea'),
                  amount: parseInt(params.get('amount'), 10) || 0
                });
              } catch (e) {}
            });
          }
        } catch (e) {}
        return oSend.apply(this, arguments);
      };
    })();
    ''';
  }

  // city_shops_max base (MAX buy/sell buttons inside city shops)
  // RC keys: snippet_city_shops_max_js + snippet_city_shops_max_version
  static String _cityShopsMaxBaseJS() {
    return '''
    (function() {
      const BUY_CLASS = 'pda-buy-100-btn';
      const SELL_CLASS = 'pda-sell-max-btn';
      const STYLE_ID = 'pda-shop-max-style';
      const BUY_LABEL = 'MAX';
      const SELL_LABEL = 'MAX';

      function parseNumber(text) {
        if (!text) return 0;
        const clean = String(text).replace(/[^0-9]/g, '');
        return clean ? parseInt(clean, 10) : 0;
      }

      function parseMoney(text) {
        if (!text) return 0;
        let clean = String(text).split('\$').join('').split(',').join('').trim().toLowerCase();
        let multiplier = 1;
        if (clean.endsWith('b')) {
          multiplier = 1000000000;
          clean = clean.slice(0, -1);
        } else if (clean.endsWith('m')) {
          multiplier = 1000000;
          clean = clean.slice(0, -1);
        } else if (clean.endsWith('k')) {
          multiplier = 1000;
          clean = clean.slice(0, -1);
        }
        const value = parseFloat(clean.replace(/[^0-9.]/g, ''));
        return Number.isNaN(value) ? 0 : Math.floor(value * multiplier);
      }

      function findMoney() {
        const moneyEl = document.querySelector('#user-money') ||
          document.querySelector('[data-currency-money]') ||
          document.querySelector('.user-information .money');
        if (!moneyEl) return 0;
        const attr = moneyEl.getAttribute('data-money') || moneyEl.getAttribute('data-currency-money');
        if (attr) return parseNumber(attr);
        return parseMoney(moneyEl.textContent);
      }

      function hasMoneyIndicator() {
        return !!(document.querySelector('#user-money') ||
          document.querySelector('[data-currency-money]') ||
          document.querySelector('.user-information .money'));
      }

      function findPrice(card) {
        const priceEl = card.querySelector(':scope > .desc > .price');
        if (priceEl) return parseMoney(priceEl.textContent);
        const text = card.innerText || card.textContent || '';
        const match = text.match(new RegExp('[\$][ ]*([0-9][0-9,]*(?:[.][0-9]+)?)[ ]*([kmb])?', 'i'));
        if (!match) return 0;
        return parseMoney('\$' + match[1] + (match[2] || ''));
      }

      function findStock(card) {
        const stockEl = card.querySelector(':scope > .desc > .stock');
        if (stockEl) {
          const t = stockEl.textContent;
          if (/out of stock/i.test(t)) return 0;
          const m = t.match(new RegExp('[(][ ]*([0-9,]+)[ ]+in[ ]+stock[ ]*[)]', 'i'));
          if (m) return parseNumber(m[1]);
        }
        return -1;
      }

      function setNativeInputValue(input, value) {
        const proto = window.HTMLInputElement && window.HTMLInputElement.prototype;
        const descriptor = proto && Object.getOwnPropertyDescriptor(proto, 'value');
        if (descriptor && descriptor.set) {
          descriptor.set.call(input, String(value));
        } else {
          input.value = value;
        }
        const tracker = input._valueTracker;
        if (tracker) tracker.setValue('');
        input.dispatchEvent(new Event('input', { bubbles: true }));
        input.dispatchEvent(new Event('change', { bubbles: true }));
        // Shop sell form only enables the SELL button on keyup,
        // so a synthetic set needs key events too or the button stays off
        try {
          input.dispatchEvent(new KeyboardEvent('keydown', { bubbles: true, key: '0', keyCode: 48 }));
          input.dispatchEvent(new KeyboardEvent('keyup', { bubbles: true, key: '0', keyCode: 48 }));
        } catch (e) {}
        if (window.jQuery) {
          try { window.jQuery(input).val(value).trigger('change').trigger('keyup'); } catch (e) {}
        }
      }

      function findBuyInput(card) {
        const wrap = card.querySelector(':scope > .buy-act-wrap');
        if (!wrap) return null;
        return wrap.querySelector('input[name="buyAmount[]"]') ||
          wrap.querySelector('input[name^="buyAmount"]') ||
          wrap.querySelector('input.input-money') ||
          wrap.querySelector('input[class*="buyAmountInput"]');
      }

      function findSellInput(card) {
        return card.querySelector(':scope > li.amount input[id^="sell"]') ||
          card.querySelector(':scope > li.amount input.input-money');
      }

      function getBuyTarget(card, input) {
        const price = findPrice(card);
        const money = findMoney();
        const stock = findStock(card);
        const maxFromInput = parseNumber(input.getAttribute('max'));

        let quantity = 100;
        if (price > 0 && money > 0) {
          quantity = Math.min(quantity, Math.floor(money / price));
        }
        if (stock >= 0) {
          quantity = Math.min(quantity, stock);
        }
        if (maxFromInput > 0) {
          quantity = Math.min(quantity, maxFromInput);
        }
        if (!isFinite(quantity) || quantity < 0) return 0;
        return quantity;
      }

      function getSellTarget(input) {
        const dataMoney = parseNumber(input.getAttribute('data-money'));
        const maxFromInput = parseNumber(input.getAttribute('max'));
        if (dataMoney > 0 && maxFromInput > 0) return Math.min(dataMoney, maxFromInput);
        if (dataMoney > 0) return dataMoney;
        if (maxFromInput > 0) return maxFromInput;
        return 0;
      }

      function injectStyle() {
        if (document.getElementById(STYLE_ID)) return;

        // Shared style for the small inline MAX buttons (buy + sell).
        // Explicit bg/color so they stay readable in dark mode.
        const btnCss =
          'display:inline-block !important;' +
          'margin:0 0 0 4px !important;' +
          'padding:0 4px !important;' +
          'height:16px !important;' +
          'line-height:14px !important;' +
          'font-size:9px !important;' +
          'font-weight:bold !important;' +
          'letter-spacing:0.3px !important;' +
          'background:#777 !important;' +
          'color:#fff !important;' +
          'border:1px solid #555 !important;' +
          'border-radius:3px !important;' +
          'cursor:pointer !important;' +
          'white-space:nowrap !important;' +
          'vertical-align:middle !important;';

        // Buy keeps btnCss inline 
        // Sell adds drops onto its own line
        const sellExtraCss =
          'display:block !important;' +
          'width:-webkit-fit-content !important;' +
          'width:fit-content !important;' +
          'margin:6px 0 0 auto !important;';

        const buyRule = '.' + BUY_CLASS + '{' + btnCss + '}';
        const sellRule = '.' + SELL_CLASS + '{' + btnCss + sellExtraCss + '}';

        const style = document.createElement('style');
        style.id = STYLE_ID;
        style.textContent = buyRule + ' ' + sellRule;
        document.head.appendChild(style);
      }

      function injectButtons() {
        if (!hasMoneyIndicator()) return;
        injectStyle();

        document.querySelectorAll('.item-desc').forEach((card) => {
          const wrap = card.querySelector(':scope > .buy-act-wrap');
          if (!wrap) return;
          if (card.querySelector('.' + BUY_CLASS)) return;
          if (!findBuyInput(card)) return;

          const price = card.querySelector(':scope > .desc > .price');
          const name = card.querySelector(':scope > .desc > .name');
          const slot = price || name;
          if (!slot) return;

          const buyButton = document.createElement('button');
          buyButton.type = 'button';
          buyButton.className = BUY_CLASS;
          buyButton.textContent = BUY_LABEL;
          buyButton.title = 'Buy max affordable / in stock';
          buyButton.dataset.pdaBuyMax = '1';

          buyButton.addEventListener('click', (event) => {
            event.preventDefault();
            event.stopPropagation();
            const liveCard = buyButton.closest('.item-desc');
            if (!liveCard) return;
            const liveInput = findBuyInput(liveCard);
            if (liveInput) setNativeInputValue(liveInput, getBuyTarget(liveCard, liveInput));
          });

          slot.appendChild(buyButton);
        });

        document.querySelectorAll('ul.item').forEach((card) => {
          if (card.querySelector('.' + SELL_CLASS)) return;
          const input = findSellInput(card);
          if (!input) return;
          const slot = input.closest('li.amount') || card.querySelector(':scope > li.amount');
          if (!slot) return;

          const sellButton = document.createElement('button');
          sellButton.type = 'button';
          sellButton.className = SELL_CLASS;
          sellButton.textContent = SELL_LABEL;
          sellButton.title = 'Sell all owned';
          sellButton.dataset.pdaSellMax = '1';

          sellButton.addEventListener('click', (event) => {
            event.preventDefault();
            event.stopPropagation();
            const liveCard = sellButton.closest('ul.item');
            if (!liveCard) return;
            const liveInput = findSellInput(liveCard);
            if (liveInput) setNativeInputValue(liveInput, getSellTarget(liveInput));
          });

          slot.appendChild(sellButton);
        });
      }

      injectButtons();

      if (!window.__pdaShopMaxObserver) {
        window.__pdaShopMaxObserver = new MutationObserver(() => injectButtons());
        window.__pdaShopMaxObserver.observe(document.body, { childList: true, subtree: true });
      }

      return 123;
    })();
    ''';
  }

  // travel_remove_plane base
  // RC keys: snippet_travel_remove_plane_js + snippet_travel_remove_plane_version
  static String _travelRemovePlaneBaseJS() {
    return '''
      (function() {
        if (!document.getElementById('pda-remove-plane')) {
          var s = document.createElement('style');
          s.id = 'pda-remove-plane';
          s.textContent = '[class*="airspaceScene___"],[class*="factWrapper___"]{display:none !important;}';
          document.head.appendChild(s);
        }
        return 123;
      })();
    ''';
  }

  // travel_buy_max base (MAX/FILL buttons in foreign stock shops)
  // RC keys: snippet_travel_buy_max_js + snippet_travel_buy_max_version
  // preventBasketKeyboard is passed in via window.__pdaPreventBasketKeyboard (defaults true)
  static String _travelBuyMaxBaseJS() {
    return '''
    (function() {
      var preventBasketKeyboard = window.__pdaPreventBasketKeyboard !== false;

      function parseMoney(text) {
        var clean = text.split('\$').join('').trim().toLowerCase();
        var multiplier = 1;
        if (clean.endsWith('m')) {
            multiplier = 1000000;
            clean = clean.substring(0, clean.length - 1);
        } else if (clean.endsWith('b')) {
            multiplier = 1000000000;
            clean = clean.substring(0, clean.length - 1);
        } else if (clean.endsWith('k')) {
            multiplier = 1000;
            clean = clean.substring(0, clean.length - 1);
        }

        clean = clean.replace(/[^0-9.]/g, '');

        var val = parseFloat(clean);
        if (isNaN(val)) return 0;
        return Math.floor(val * multiplier);
      }

      function addFillMaxButtons() {

        // 0. SAFETY CHECK: Ensure we can detect user money
        // If we can't find money, we might be elsewhere (e.g. Bank)
        // or simply can't calculate the max amount
        const moneyElCheck = document.querySelector('#user-money') || document.querySelector('[data-currency-money]') || document.querySelector('.user-information .money');
        if (!moneyElCheck) {
            return;
        }

        // Improved Mode Detection
        const isHorizontalMode = () => {
            // Baskets (buyCell) only exist in the narrow layout
            if (document.querySelector('[class*="buyCell___"]')) {
                return false;
            }

            // 1. Check for VISIBLE "Type" header
            const headers = Array.from(document.querySelectorAll('[class*="itemsHeader___"] > div'));
            const visibleTypeHeader = headers.find(h =>
                h.textContent.trim().toUpperCase() === 'TYPE' && h.offsetParent !== null
            );

            if (visibleTypeHeader) {
                 return true;
            }

            // 2. Check Button Text
            const buyBtn = document.querySelector('button.torn-btn[type="submit"]');
            if (buyBtn) {
                const text = buyBtn.innerText.trim().toUpperCase();
                if (text === 'BUY') {
                    return true;
                }
            }

            // 3. Fallback to width
            return window.innerWidth > 700;
        };

        const isHorizontal = isHorizontalMode();

        // 1. CSS INJECTION
        let style = document.getElementById('pda-buy-max-style');
        if (!style) {
            style = document.createElement('style');
            style.id = 'pda-buy-max-style';
            document.head.appendChild(style);
        }

        // VERTICAL CSS
        const verticalCSS =
            '[class*="row___"], [class*="stockHeader___"] { gap: 0 !important; }' +
            '[class*="row___"] > div, [class*="stockHeader___"] > div { padding-left: 2px !important; padding-right: 2px !important; margin: 0 !important; }' +
            '[class*="stockHeader___"] > div:nth-child(3), [class*="row___"] > div:nth-child(3) { display: none !important; }' +
            '[class*="stockHeader___"] > div:nth-child(4), [class*="row___"] > div:nth-child(4), [class*="stockHeader___"] > div:nth-child(5), [class*="row___"] > div:nth-child(5) { flex: 0 0 auto !important; width: auto !important; min-width: 0 !important; max-width: none !important; }' +
            '[class*="itemName___"] { flex: 1 1 auto !important; min-width: 40px !important; overflow: hidden !important; }' +
            '[class*="itemName___"] button { white-space: nowrap !important; overflow: hidden !important; text-overflow: ellipsis !important; max-width: 100% !important; display: block !important; }' +
            '[class*="buyCell___"] { flex: 0 0 auto !important; width: auto !important; max-width: none !important; }';

        // HORIZONTAL CSS
        const horizontalCSS =
            '[class*="itemsHeader___"] > div:nth-child(3) { display: none !important; }' +
            'li > div[class*="row___"] > div:nth-child(3) { display: none !important; }' +
            '[class*="tabletColE___"] { min-width: 100px !important; overflow: visible !important; }';

        const desiredMode = isHorizontal ? 'horizontal' : 'vertical';
        if (style.getAttribute('data-mode') !== desiredMode) {
            style.setAttribute('data-mode', desiredMode);
            style.innerHTML = isHorizontal ? horizontalCSS : verticalCSS;
        }

        // 2. JS HIDING FOR HORIZONTAL MODE (Type Column)
        if (isHorizontal) {
            // Hide Header
            const headers = document.querySelectorAll('[class*="itemsHeader___"] > div');
            headers.forEach((h, index) => {
                if (h.textContent.trim().toUpperCase() === 'TYPE') {
                    h.style.display = 'none';
                    // Also try to hide the corresponding column in rows if we found the index
                    const rows = document.querySelectorAll('li > div[class*="row___"]');
                    rows.forEach(row => {
                        if (row.children.length > index) {
                            row.children[index].style.display = 'none';
                        }
                    });
                }
            });
        }

        // 3. BUTTON INJECTION
        const buttons = document.querySelectorAll('button.torn-btn[type="submit"]');

        buttons.forEach(btn => {
            if (btn.dataset.pdaMaxAdded) return;

            // Ensure button is inside a list item (item row)
            // in order to prevent injection on pages like Bank in Cayman
            if (!btn.closest('li')) return;

            btn.dataset.pdaMaxAdded = 'true';

            const maxBtn = document.createElement('button');
            maxBtn.innerText = 'MAX';
            maxBtn.className = 'torn-btn pda-max-btn';
            maxBtn.style.padding = '0 8px';
            maxBtn.style.fontSize = '11px';
            maxBtn.style.height = '30px';
            maxBtn.style.lineHeight = '12px';
            maxBtn.type = 'button';

            if (btn.parentNode) {
                const wrapper = document.createElement('div');
                wrapper.style.display = 'inline-flex';
                wrapper.style.flexDirection = 'row';
                wrapper.style.alignItems = 'center';
                wrapper.style.marginTop = '3px';

                btn.parentNode.insertBefore(wrapper, btn);

                wrapper.appendChild(btn);
                wrapper.appendChild(maxBtn);

                btn.style.flex = '0 0 auto';
                btn.style.width = 'auto';
                btn.style.margin = '0';
                btn.style.marginBottom = '0';
                btn.style.marginRight = '5px';

                maxBtn.style.flex = '0 0 auto';
                maxBtn.style.margin = '0';
            }

            // 4. CALCULATION LOGIC
            maxBtn.onclick = (e) => {
                e.preventDefault();
                e.stopPropagation();

                const form = btn.form;
                const li = btn.closest('li');
                const currentIsHorizontal = isHorizontalMode();

                let money = 0;
                const moneyEl = document.querySelector('#user-money') || document.querySelector('[data-currency-money]');
                if (moneyEl) {
                  const txt = moneyEl.getAttribute('data-money') || moneyEl.textContent;
                  money = parseInt(txt.replace(/[^0-9]/g, ''));
                }

                let cost = 0;
                let stock = 0;
                let capacityLeft = 1000;

                let limitFromInput = 0;
                if (form) {
                    const input = form.querySelector('input.input-money');
                    if (input && input.getAttribute('data-money')) {
                        limitFromInput = parseInt(input.getAttribute('data-money'));
                    }
                }

                if (currentIsHorizontal) {
                    // ===== HORIZONTAL MODE =====

                    if (li) {
                        // 1. Cost Detection (Match Dart Logic: Scan spans)
                        const spans = li.querySelectorAll('span');
                        for (const span of spans) {
                            const txt = span.textContent.trim();
                            if (txt.includes('\$') && span.getAttribute('aria-hidden') !== 'true') {
                                 cost = parseMoney(txt);
                            }
                        }

                        // 2. Stock Detection
                        // Try specific class
                        let stockCell = li.querySelector('[class*="tabletColC___"]');
                        if (stockCell) {
                            const stockText = stockCell.textContent.trim();
                            const match = stockText.match(new RegExp('([0-9,]+)'));
                            if (match) {
                                stock = parseInt(match[1].split(',').join(''));
                            }
                        } else {
                            // Fallback: Look for "Stock" text
                             const all = li.querySelectorAll('*');
                            for (let el of all) {
                                if (el.textContent.toLowerCase().includes('stock')) {
                                    const match = el.textContent.match(new RegExp('([0-9,]+)'));
                                    if (match) {
                                        stock = parseInt(match[1].split(',').join(''));
                                        break;
                                    }
                                }
                            }
                        }
                    }

                } else {
                    // ===== VERTICAL MODE =====
                    const buyPanel = btn.closest('div[class*="buyPanel___"]');
                    if (buyPanel) {
                        const question = buyPanel.querySelector('p[class*="question___"]');
                        if (question) {
                            const parts = question.textContent.split('\$');
                            if (parts.length > 1) {
                                cost = parseMoney(parts[parts.length - 1]);
                            }
                        }
                    }

                    if (cost === 0 && li) {
                        const cells = li.querySelectorAll('div[class*="cell___"]');
                        for (const cell of cells) {
                            const txt = cell.textContent.toLowerCase();
                            if (txt.includes('cost') && txt.includes('\$')) {
                                const parts = cell.textContent.split('\$');
                                if (parts.length > 1) {
                                    cost = parseMoney(parts[parts.length - 1]);
                                    break;
                                }
                            }
                        }
                    }
                        if (li) {
                        const inlineStock = li.querySelector('[class*="inlineStock___"]');
                        if (inlineStock) {
                            const match = inlineStock.textContent.match(new RegExp('x([0-9,]+)'));
                            if (match) {
                                stock = parseInt(match[1].split(',').join(''));
                            }
                        }

                        if (stock === 0) {
                            const cells = li.querySelectorAll('div[class*="cell___"]');
                            for (const cell of cells) {
                                const txt = cell.textContent.toLowerCase();
                                if (txt.includes('stock')) {
                                    const match = cell.textContent.match(new RegExp('stock[ ]*([0-9,]+)', 'i')) || cell.textContent.match(new RegExp('([0-9,]+)'));
                                    if (match) {
                                        stock = parseInt(match[1].split(',').join(''));
                                    }
                                }
                            }
                        }
                    }

                }

                const msgEl = document.querySelector('[class*="messageContent___"]');
                const carrying = msgEl ? msgEl.textContent.match(new RegExp('carrying[ ]*([0-9,]+)[ ]*/[ ]*([0-9,]+)')) : null;
                if (carrying) {
                    capacityLeft = parseInt(carrying[2].split(',').join('')) - parseInt(carrying[1].split(',').join(''));
                }

                let max = 0;
                let maxAffordable = 999999;
                if (cost > 0) {
                    maxAffordable = Math.floor(money / cost);
                }

                const effectiveStock = stock > 0 ? stock : 999999;
                const effectiveCapacity = capacityLeft >= 0 ? capacityLeft : 999999;

                max = Math.min(effectiveStock, effectiveCapacity, maxAffordable);

                if (limitFromInput > 0) {
                    max = Math.min(limitFromInput, maxAffordable);
                }

                if (form) {
                    const input = form.querySelector('input.input-money');
                    if (input) {
                        input.value = max;
                        input.dispatchEvent(new Event('input', { bubbles: true }));
                        input.dispatchEvent(new Event('change', { bubbles: true }));
                    }
                }
            };
        });

        // 5. PREVENT KEYBOARD ON BASKET (when enabled)
        // We watch who's actually tapping 
        // If the user really tapped the input (pointerdown), we let the keyboard show 
        //.If something else focused it (like Torn auto-focusing when the basket opens), 
        // we blur() right away so iOS never opens it
        if (preventBasketKeyboard) {
          const pdaLockInput = (input) => {
              if (!input || input.dataset.pdaNoKeyboard) return;
              const itype = (input.getAttribute('type') || 'text').toLowerCase();
              if (itype === 'button' || itype === 'submit' || itype === 'hidden' || itype === 'reset') return;
              input.dataset.pdaNoKeyboard = 'true';
              input.setAttribute('inputmode', 'none');
              input.addEventListener('blur', () => {
                  input.setAttribute('inputmode', 'none');
              });
          };

          document.querySelectorAll('input.input-money, [class*="buyPanel___"] input').forEach(pdaLockInput);

          if (!window.__pdaBasketKeyboardGuard) {
              window.__pdaBasketKeyboardGuard = true;
              const pdaUserTapped = new WeakSet();

              // Capture pointerdown on money inputs so focusin can tell user tap from auto-focus
              document.addEventListener('pointerdown', (e) => {
                  if (window.__pdaPreventBasketKeyboard === false) return;
                  const t = e.target;
                  if (t && t.tagName === 'INPUT' && (t.matches('input.input-money') || t.closest('[class*="buyPanel___"]'))) {
                      pdaUserTapped.add(t);
                  }
              }, true);

              document.addEventListener('focusin', (e) => {
                  if (window.__pdaPreventBasketKeyboard === false) return;
                  const t = e.target;
                  if (t && t.tagName === 'INPUT' && (t.matches('input.input-money') || t.closest('[class*="buyPanel___"]'))) {
                      pdaLockInput(t);
                      if (pdaUserTapped.has(t)) {
                          // Real user tap — allow keyboard
                          pdaUserTapped.delete(t);
                          t.removeAttribute('inputmode');
                      } else {
                          // Programmatic auto-focus — kill it before iOS shows keyboard
                          t.blur();
                      }
                  }
              }, true);
          }
        }
      }

      addFillMaxButtons();
      if (!window.__pdaBuyMaxObserver) {
        window.__pdaBuyMaxObserver = new MutationObserver((mutations) => {
          addFillMaxButtons();
        });
        window.__pdaBuyMaxObserver.observe(document.body, { childList: true, subtree: true });
      }
    })();
    ''';
  }

  // travel_basket base (marks and raises basket rows in foreign stock shops)
  // RC keys: snippet_travel_basket_js + snippet_travel_basket_version
  static String _travelBasketBaseJS() {
    return '''
    (function() {
      var args = window.__pdaBasketArgs || {};
      var items = args.items || [];
      var marks = ['pda-basket-item', 'pda-basket-alternative', 'pda-basket-empty'];

      function unmark(li) {
        li.classList.remove.apply(li.classList, marks);
        li.style.order = '';
        var qty = li.querySelector('[data-pda-qty]');
        if (qty) qty.removeAttribute('data-pda-qty');
      }

      function clear() {
        window.__pdaBasketCarried = null;
        var marked = document.querySelectorAll('.pda-basket-item, .pda-basket-alternative, .pda-basket-empty');
        for (var i = 0; i < marked.length; i++) unmark(marked[i]);
        var shops = document.querySelectorAll('.pda-basket-shop');
        for (var j = 0; j < shops.length; j++) shops[j].classList.remove('pda-basket-shop');
        var top = document.querySelector('.pda-basket-top');
        if (top) {
          top.classList.remove('pda-basket-top');
          top.removeAttribute('data-pda-basket');
        }
      }

      if (!items.length) {
        clear();
        window.__pdaBasketApply = function() {};
        return;
      }

      function rowItemId(row) {
        var img = row.querySelector('img.torn-item');
        var src = img ? (img.getAttribute('src') || '') : '';
        var at = src.indexOf('/items/');
        return at === -1 ? '' : src.substring(at + 7).split('/')[0];
      }

      // -1 when the stock can't be read
      function rowStock(row) {
        var spans = row.querySelectorAll('span');
        for (var i = 0; i < spans.length; i++) {
          if (spans[i].textContent.toLowerCase().indexOf('stock') !== -1 && spans[i].parentNode) {
            var digits = spans[i].parentNode.textContent.replace(new RegExp('[^0-9]', 'g'), '');
            return digits ? parseInt(digits, 10) : 0;
          }
        }
        var cell = row.querySelector('[class*="tabletColC___"]');
        var match = cell ? cell.textContent.match(new RegExp('[0-9,]+')) : null;
        return match ? parseInt(match[0].split(',').join(''), 10) : -1;
      }

      function readCarrying() {
        var msg = document.querySelector('[class*="messageContent___"]');
        var match = msg ? msg.textContent.match(new RegExp('carrying[ ]*([0-9,]+)[ ]*/[ ]*([0-9,]+)')) : null;
        if (match) window.__pdaBasketCarried = { country: args.country, carried: parseInt(match[1].split(',').join(''), 10) };
        var last = window.__pdaBasketCarried;
        return last && last.country === args.country ? last.carried : null;
      }

      if (!document.getElementById('pda-basket-style')) {
        var style = document.createElement('style');
        style.id = 'pda-basket-style';
        style.innerHTML =
          '.pda-basket-shop { display: flex !important; flex-direction: column; }' +
          '.pda-basket-shop > [class*="itemsHeader___"] { order: -100; }' +
          '.pda-basket-item > [class*="row___"] { box-shadow: inset 0 0 0 2px #43a047 !important; background-color: rgba(67, 160, 71, 0.18) !important; }' +
          '.pda-basket-alternative > [class*="row___"] { box-shadow: inset 0 0 0 2px #ffa000 !important; background-color: rgba(255, 160, 0, 0.2) !important; }' +
          '.pda-basket-empty > [class*="row___"] { box-shadow: inset 0 0 0 2px #757575 !important; opacity: 0.5; }' +
          'button[data-pda-qty]::after { content: attr(data-pda-qty) !important; display: inline !important; margin-left: 6px; font-weight: bold; color: #7cc47f; }' +
          '.pda-basket-alternative button[data-pda-qty]::after { color: #ffb74d; }' +
          '.pda-basket-empty button[data-pda-qty]::after { color: #9e9e9e; }' +
          '.pda-basket-top::before { content: attr(data-pda-basket); display: block; padding: 6px 10px; margin-bottom: 6px; border-radius: 5px; background: #2e7d32; color: #fff; font-weight: bold; }';
        document.head.appendChild(style);
      }

      function mark(li, css, qty, position) {
        if (!li.classList.contains(css)) {
          li.classList.remove.apply(li.classList, marks);
          li.classList.add(css);
        }
        var order = String(position - 50);
        if (li.style.order !== order) li.style.order = order;
        var shop = li.parentElement;
        if (shop && !shop.classList.contains('pda-basket-shop')) shop.classList.add('pda-basket-shop');
        var name = li.querySelector('[class*="itemName___"] button');
        var text = '×' + qty;
        if (name && name.getAttribute('data-pda-qty') !== text) name.setAttribute('data-pda-qty', text);
      }

      function apply() {
        var rows = document.querySelectorAll('div[class*="stockTableWrapper"] div[class*="row___"]');
        if (!rows.length) return;
        var byId = {};
        for (var i = 0; i < rows.length; i++) byId[rowItemId(rows[i])] = rows[i];

        var wanted = [];
        var total = 0;
        for (var j = 0; j < items.length; j++) {
          var entry = items[j];
          var row = byId[String(entry.id)];
          if (!row) {
            total += entry.qty;
            continue;
          }
          var alt = entry.alternative ? byId[String(entry.alternative)] : null;
          var chosen = row;
          var css = 'pda-basket-item';
          if (rowStock(row) === 0) {
            if (alt && rowStock(alt) !== 0) {
              chosen = alt;
              css = 'pda-basket-alternative';
            } else {
              css = 'pda-basket-empty';
            }
          }
          if (css !== 'pda-basket-empty') total += entry.qty;
          wanted.push({ li: chosen.closest('li') || chosen, css: css, qty: entry.qty, position: j });
        }

        var keep = wanted.map(function(w) { return w.li; });
        var marked = document.querySelectorAll('.pda-basket-item, .pda-basket-alternative, .pda-basket-empty');
        for (var k = 0; k < marked.length; k++) {
          if (keep.indexOf(marked[k]) === -1) unmark(marked[k]);
        }
        for (var m = 0; m < wanted.length; m++) mark(wanted[m].li, wanted[m].css, wanted[m].qty, wanted[m].position);

        var carried = readCarrying();
        var bought = carried === null ? 0 : Math.max(0, carried - (args.carriedAtLanding || 0));
        var line = 'Basket ' + bought + '/' + total;
        var firstShop = document.querySelector('div[class*="stockTableWrapper"]');
        var top = firstShop ? firstShop.parentElement : null;
        if (top) {
          if (!top.classList.contains('pda-basket-top')) top.classList.add('pda-basket-top');
          if (top.getAttribute('data-pda-basket') !== line) top.setAttribute('data-pda-basket', line);
        }
      }

      window.__pdaBasketApply = apply;
      apply();
      if (!window.__pdaBasketObserver) {
        window.__pdaBasketObserver = new MutationObserver(function() {
          window.__pdaBasketApply();
        });
        window.__pdaBasketObserver.observe(document.body, { childList: true, subtree: true, characterData: true });
      }
    })();
    ''';
  }

  // bars_double_click base
  // RC keys: snippet_bars_double_click_js + snippet_bars_double_click_version
  static String _barsDoubleClickBaseJS() {
    return '''
      (function() {
        if (window.pdaBarsListenerAdded) {
          return;
        }

        const ua = navigator.userAgent || '';
        const isIOS = ua.indexOf('iPhone') > -1 || ua.indexOf('iPad') > -1 || ua.indexOf('iPod') > -1;

        function onEnergyClick() {
          window.location.href = 'https://www.torn.com/gym.php';
        }

        function onNerveClick() {
          window.location.href = 'https://www.torn.com/crimes.php';
        }

        function addBarsListener() {
          const barElements = Array.from(document.querySelectorAll('[class*="bar___"]'));
          const energyBar = barElements.find((el) => (el.getAttribute('class') || '').includes('energy___'));
          const nerveBar = barElements.find((el) => (el.getAttribute('class') || '').includes('nerve___'));

          if (!energyBar || !nerveBar) {
            return false;
          }

          if (isIOS) {
            let energyClickCount = 0;
            let nerveClickCount = 0;
            const doubleClickInterval = 1500;

            energyBar.addEventListener('click', () => {
              energyClickCount++;
              if (energyClickCount === 1) {
                setTimeout(() => {
                  if (energyClickCount >= 2) {
                    onEnergyClick();
                  }
                  energyClickCount = 0;
                }, doubleClickInterval);
              }
            });

            nerveBar.addEventListener('click', () => {
              nerveClickCount++;
              if (nerveClickCount === 1) {
                setTimeout(() => {
                  if (nerveClickCount >= 2) {
                    onNerveClick();
                  }
                  nerveClickCount = 0;
                }, doubleClickInterval);
              }
            });
          } else {
            energyBar.addEventListener('dblclick', onEnergyClick);
            nerveBar.addEventListener('dblclick', onNerveClick);
          }

          window.pdaBarsListenerAdded = true;
          return true;
        }

        let pass = 0;
        const waitForBarsAndRun = setInterval(() => {
          pass++;

          let done = false;
          try {
            done = addBarsListener();
          } catch (e) {
            console.warn('PDA bars snippet aborted: ' + e);
            done = true;
          }

          if (done || pass > 20) {
            clearInterval(waitForBarsAndRun);
          }
        }, 300);
      })();
    ''';
  }

  // profile_images_https base
  // RC keys: snippet_profile_images_https_js + snippet_profile_images_https_version
  static String _profileImagesHttpsBaseJS() {
    return '''
      (function() {
        var insecure = 'http://profileimages.torn.com/';
        var secure = 'https://profileimages.torn.com/';

        function fix(img) {
          var src = img.getAttribute('src');
          if (src && src.indexOf(insecure) === 0) img.setAttribute('src', secure + src.substring(insecure.length));
          var srcset = img.getAttribute('srcset');
          if (srcset && srcset.indexOf(insecure) > -1) img.setAttribute('srcset', srcset.split(insecure).join(secure));
        }

        function scan(node) {
          if (node.nodeType !== 1 && node.nodeType !== 9) return;
          if (node.tagName === 'IMG') return fix(node);
          var imgs = node.getElementsByTagName('img');
          for (var i = 0; i < imgs.length; i++) fix(imgs[i]);
        }

        // May run before the html element exists
        scan(document);
        new MutationObserver(function(records) {
          for (var r = 0; r < records.length; r++) {
            var rec = records[r];
            if (rec.type === 'attributes') {
              if (rec.target.tagName === 'IMG') fix(rec.target);
              continue;
            }
            for (var n = 0; n < rec.addedNodes.length; n++) scan(rec.addedNodes[n]);
          }
        }).observe(document, {
          childList: true,
          subtree: true,
          attributes: true,
          attributeFilter: ['src', 'srcset'],
        });
      })();
    ''';
  }
}

// city item highlighter (RC-overridable)
String highlightCityItemsJS() => RemoteSnippets.resolve(RemoteSnippets.cityItemsHighlight);

// MAX buy/sell buttons inside city shops (RC-overridable)
String cityShopsBuy100JS() => RemoteSnippets.resolve(RemoteSnippets.cityShopsMax);

// Reports city shop purchases so the daily limit can mute restock alerts (RC-overridable)
String cityShopsPurchaseHookJS() => RemoteSnippets.resolve(RemoteSnippets.cityShopsPurchase);

// MAX buy buttons in foreign stock shops (RC-overridable)
String buyMaxAbroadJS({bool preventBasketKeyboard = true}) {
  // The base reads window.__pdaPreventBasketKeyboard (defaults to true)
  return '''
    window.__pdaPreventBasketKeyboard = $preventBasketKeyboard;
    ${RemoteSnippets.resolve(RemoteSnippets.travelBuyMax)}
  ''';
}

// Basket rows in foreign shops (RC-overridable)
String basketAbroadJS(Basket? basket, {required int carriedAtLanding}) {
  return snippetWithArgs(RemoteSnippets.travelBasket, '__pdaBasketArgs', {
    'country': basket?.countryCode,
    'items': [
      for (final entry in basket?.items.entries ?? const <MapEntry<int, int>>[])
        {'id': entry.key, 'qty': entry.value, 'alternative': basket!.alternatives[entry.key]},
    ],
    'carriedAtLanding': carriedAtLanding,
  });
}

// remove the plane animation while traveling (RC-overridable)
String travelRemovePlaneJS() => RemoteSnippets.resolve(RemoteSnippets.travelRemovePlane);

// double-click the energy/nerve bars to jump to gym/crimes (RC-overridable)
String barsDoubleClickRedirectJS() => RemoteSnippets.resolve(RemoteSnippets.barsDoubleClick);

// http advert images to https (RC-overridable)
String profileImagesHttpsJS() => RemoteSnippets.resolve(RemoteSnippets.profileImagesHttps);
