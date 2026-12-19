/* Loads the Homi House viewer the first time a house is shown.
   Three.js stays off the rest of the app. Paths follow <base href>, including
   GitHub Pages at /homizi-app/. */
(function () {
  'use strict';

  var state = 'idle';
  var queue = [];

  function asset(path) {
    var base = document.baseURI || window.location.href;
    if (base.charAt(base.length - 1) !== '/') {
      base = base.replace(/[^/]*$/, '');
    }
    return new URL(path, base).href;
  }

  function prepare(el) {
    if (!el || !el.style) {
      return;
    }
    el._homiDisposed = false;
    el.style.position = 'relative';
    el.style.width = '100%';
    el.style.height = '100%';
    el.style.overflow = 'hidden';
    el.style.background = '#101114';
    el.style.borderRadius = '16px';
    if (!el.querySelector('.homi-house-loading') && !el._homi) {
      var note = document.createElement('div');
      note.className = 'homi-house-loading';
      note.textContent = 'Building the house…';
      note.style.cssText = [
        'position:absolute',
        'inset:0',
        'display:flex',
        'align-items:center',
        'justify-content:center',
        'color:#f4f1ec',
        'font:600 14px/1.4 Inter,system-ui,sans-serif'
      ].join(';');
      el.appendChild(note);
    }
  }

  function failJob(job) {
    try {
      if (job && job.onStatus) {
        job.onStatus('fallback');
      }
    } catch (err) {
      /* The Flutter side also times out onto the flat plan. */
    }
  }

  function flush() {
    var jobs = queue;
    queue = [];
    jobs.forEach(function (job) {
      if (!job.el || job.el._homiDisposed) {
        return;
      }
      if (!window.homiziHouseApi) {
        failJob(job);
        return;
      }
      window.homiziHouseApi.mount(
        job.el,
        job.json,
        job.onBed,
        job.onAddBed,
        job.onStatus
      );
    });
  }

  function failAll() {
    state = 'failed';
    var jobs = queue;
    queue = [];
    jobs.forEach(failJob);
  }

  function loadScript(src) {
    return new Promise(function (resolve, reject) {
      var script = document.createElement('script');
      script.src = src;
      script.async = false;
      script.onload = function () {
        resolve();
      };
      script.onerror = function () {
        reject(new Error('load'));
      };
      document.head.appendChild(script);
    });
  }

  function load() {
    if (window.homiziHouseApi && window.THREE) {
      state = 'ready';
      flush();
      return;
    }
    if (state === 'loading') {
      return;
    }
    if (state === 'failed') {
      failAll();
      return;
    }
    state = 'loading';
    loadScript(asset('homi_house/three.min.js'))
      .then(function () {
        return loadScript(asset('homi_house/viewer.js'));
      })
      .then(function () {
        if (!window.homiziHouseApi || !window.THREE) {
          failAll();
          return;
        }
        state = 'ready';
        flush();
      })
      .catch(function () {
        failAll();
      });
  }

  window.homiziMountHomiHouse = function (el, json, onBed, onAddBed, onStatus) {
    prepare(el);
    queue.push({
      el: el,
      json: json,
      onBed: onBed,
      onAddBed: onAddBed,
      onStatus: onStatus
    });
    load();
  };

  window.homiziUpdateHomiHouse = function (el, json) {
    if (!el) {
      return;
    }
    if (el._homi) {
      el._homi.update(json);
    } else {
      el._homiPendingJson = json;
    }
  };

  window.homiziDisposeHomiHouse = function (el) {
    if (!el) {
      return;
    }
    el._homiDisposed = true;
    if (el._homi) {
      el._homi.dispose();
      el._homi = null;
    }
  };
})();
