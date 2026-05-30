(function () {
    const app = document.getElementById('app');
    const logEl = document.getElementById('log');

    function post(name, data) {
        const resName = (window.GetParentResourceName)
            ? window.GetParentResourceName()
            : 'ac_testbench';
        return fetch(`https://${resName}/${name}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json; charset=UTF-8' },
            body: JSON.stringify(data || {}),
        }).catch(() => {});
    }

    function setVisible(v) {
        app.classList.toggle('hidden', !v);
    }

    function addLog(text, ok) {
        const li = document.createElement('li');
        li.textContent = `[${new Date().toLocaleTimeString()}] ${text}`;
        li.className = ok ? 'log--ok' : 'log--fail';
        logEl.prepend(li);
        while (logEl.children.length > 50) logEl.removeChild(logEl.lastChild);
    }

    function gatherParams(type, btn) {
        switch (type) {
            case 'teleport':
                return {
                    x: parseFloat(document.getElementById('tpX').value),
                    y: parseFloat(document.getElementById('tpY').value),
                    z: parseFloat(document.getElementById('tpZ').value),
                };
            case 'noclip':
                return { enabled: btn.dataset.state === 'on' };
            case 'vehicle':
                return { model: document.getElementById('vehModel').value };
            case 'weapon':
                return {
                    weapon: document.getElementById('wpnName').value,
                    ammo: parseInt(document.getElementById('wpnAmmo').value, 10) || 0,
                };
            case 'money':
                return { amount: parseInt(document.getElementById('moneyAmount').value, 10) || 0 };
            default:
                return {};
        }
    }

    // Wire up action buttons
    document.querySelectorAll('button[data-action]').forEach((btn) => {
        btn.addEventListener('click', () => {
            const type = btn.dataset.action;
            post('action', { type, params: gatherParams(type, btn) });
        });
    });

    document.getElementById('closeBtn').addEventListener('click', () => {
        post('close', {});
        setVisible(false);
    });

    // Messages from the Lua client
    window.addEventListener('message', (ev) => {
        const msg = ev.data || {};
        switch (msg.action) {
            case 'setVisible':
                setVisible(msg.visible);
                break;
            case 'denied':
                addLog(`OPEN DENIED: ${msg.message || ''}`, false);
                break;
            case 'result':
                addLog(
                    `${msg.type.toUpperCase()} -> ${msg.success ? 'ALLOWED' : 'FAILED'} (${msg.reason})`,
                    !!msg.success
                );
                break;
        }
    });
})();
