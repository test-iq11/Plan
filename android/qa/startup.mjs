import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { setTimeout as delay } from 'node:timers/promises';

const packageName = 'iq.school.khattati.plan';
const apk = process.argv[2];
assert.ok(apk, 'Pass a signed, debuggable APK to the Android launch test.');
const adb = (...args) => execFileSync('adb', args, {encoding:'utf8',timeout:30000}).trim();

function adbOutput(...args) {
  try {
    return adb(...args);
  } catch (error) {
    return String(error.stdout || error.stderr || '').trim();
  }
}

function appCrash() {
  const crash = adbOutput('logcat','-b','crash','-d','-v','brief');
  return crash.includes(packageName) ? crash : '';
}

function androidProcess() {
  const pid = adbOutput('shell','pidof',packageName).split(/\s+/)[0];
  if (/^\d+$/.test(pid)) return pid;
  const rows = adbOutput('shell','ps','-A','-o','PID,NAME').split('\n');
  const process = rows.map(row => row.trim().split(/\s+/))
    .find(([number,name]) => /^\d+$/.test(number) && name === packageName);
  if (process) return process[0];
  const crash = appCrash();
  if (crash) {
    const error = new Error('The installed app exited on startup:\n' + crash);
    error.androidCrash = true;
    throw error;
  }
  return '';
}

function launchApp() {
  return adb('shell','am','start','-W','-a','android.intent.action.MAIN',
    '-c','android.intent.category.LAUNCHER','-n',packageName+'/.MainActivity');
}

async function until(read, description) {
  const deadline = Date.now() + 45000;
  let previousError;
  while (Date.now() < deadline) {
    try {
      const value = await read();
      if (value) return value;
    } catch (error) {
      if (error.androidCrash) throw error;
      previousError = error;
    }
    await delay(500);
  }
  throw new Error('Timed out waiting for ' + description, {cause:previousError});
}

async function openInspector() {
  const pid = await until(androidProcess,'Android process');
  adb('forward','tcp:9229','localabstract:webview_devtools_remote_'+pid);
  return until(async () => {
    const response = await fetch('http://127.0.0.1:9229/json/list');
    const screens = await response.json();
    const screen = screens.find(item => item.url.startsWith('file:///android_asset/index.html'));
    return screen && screen.webSocketDebuggerUrl;
  },'packaged WebView asset');
}

function attach(address) {
  const socket = new WebSocket(address);
  const ready = new Promise((resolve,reject) => {
    socket.addEventListener('open',resolve,{once:true});
    socket.addEventListener('error',reject,{once:true});
  });
  let serial = 0;
  const pending = new Map();
  socket.addEventListener('message',event => {
    const result = JSON.parse(event.data);
    if (!pending.has(result.id)) return;
    const {resolve,reject,timeout} = pending.get(result.id);
    pending.delete(result.id);
    clearTimeout(timeout);
    const exception = result.result && result.result.exceptionDetails;
    if (result.error || exception) reject(new Error(JSON.stringify(result.error || exception)));
    else resolve(result.result.result.value);
  });
  return {
    async run(expression) {
      await ready;
      return new Promise((resolve,reject) => {
        const id = ++serial;
        const timeout = setTimeout(() => {
          pending.delete(id);
          reject(new Error('WebView evaluation timed out'));
        }, 6500);
        pending.set(id,{resolve,reject,timeout});
        socket.send(JSON.stringify({id,method:'Runtime.evaluate',params:{expression,returnByValue:true}}));
      });
    },
    close() { socket.close(); },
  };
}

try {
  console.log(adb('install','-r',apk));
  adb('logcat','-b','crash','-c');
  adb('shell','cmd','connectivity','airplane-mode','enable');
  console.log(launchApp());
  let inspector = attach(await openInspector());
  try {
    await until(() => inspector.run("document.querySelectorAll('.daily-session').length === 2"),'both daily sessions');
    assert.equal(await inspector.run("JSON.parse(document.getElementById('catalog-data').textContent).length"),503);
    await inspector.run("location.hash='annual'");
    await until(() => inspector.run("Boolean(document.querySelector('#annual-form'))"),'annual tab');
    assert.equal(await inspector.run("document.querySelectorAll('select[name=paperStyle] option').length"),16);
    await inspector.run("document.querySelector('[data-action=annual-sample]').click()");
    await until(() => inspector.run("document.querySelectorAll('.lesson-link').length === 92"),'generated annual topics');
    await inspector.run(`var picker=document.querySelector('select[name=paperStyle]');
      picker.value='emerald'; picker.dispatchEvent(new Event('input',{bubbles:true}));`);
    assert.equal(await inspector.run("document.querySelector('.paper-annual').dataset.paperStyle"),'emerald');
    assert.equal(await inspector.run("JSON.parse(KhattatiStorage.read()).annual.paperStyle"),'emerald');
  } finally {
    inspector.close();
  }
  adb('shell','am','force-stop',packageName);
  console.log(launchApp());
  inspector = attach(await openInspector());
  try {
    await until(() => inspector.run("document.querySelectorAll('.daily-session').length === 2"),'relaunch');
    await inspector.run("location.hash='annual'");
    await until(() => inspector.run("document.querySelector('select[name=paperStyle]') && document.querySelector('select[name=paperStyle]').value === 'emerald'"),'saved design after process restart');
  } finally {
    inspector.close();
  }
  console.log('Android opened the APK offline, rendered both plans, and retained settings after restarting.');
} catch (error) {
  console.error(adbOutput('logcat','-b','crash','-d','-v','brief'));
  console.error(adbOutput('logcat','-d','-t','2500','ActivityManager:I','ActivityTaskManager:I','AndroidRuntime:E','chromium:E','*:S')
    .split('\n').filter(line => line.includes(packageName) || /AndroidRuntime|chromium/.test(line)).slice(-90).join('\n'));
  console.error(adbOutput('shell','dumpsys','webviewupdate'));
  throw error;
}
