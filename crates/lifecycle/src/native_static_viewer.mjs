// SPDX-License-Identifier: Apache-2.0
import {createServer} from 'node:http';
import {createInterface} from 'node:readline';
import {once} from 'node:events';
import {extname} from 'node:path';
import {pathToFileURL} from 'node:url';

const input = createInterface({input: process.stdin, crlfDelay: Infinity});
let stopped = false;
let server;
let ordinaryPort;
const close = () => {
    if (stopped) return;
    stopped = true;
    if (!server) return;
    if (ordinaryPort === undefined) {
        server.close();
    } else {
        // The parent uses this private stdout receipt only together with EOF
        // and return of the original owned process group.
        server.close(error => {
            if (!error) process.stdout.write(`closed ${ordinaryPort}\n`);
        });
    }
    server.closeAllConnections();
};
input.once('close', close);

const mediaTypes = {
    '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8',
    '.js': 'text/javascript; charset=utf-8', '.mjs': 'text/javascript; charset=utf-8',
    '.json': 'application/json', '.txt': 'text/plain; charset=utf-8',
    '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.webp': 'image/webp',
    '.avif': 'image/avif', '.svg': 'image/svg+xml', '.glb': 'model/gltf-binary',
    '.woff': 'font/woff', '.woff2': 'font/woff2', '.wasm': 'application/wasm',
    '.wav': 'audio/wav', '.ogg': 'audio/ogg', '.mp3': 'audio/mpeg',
    '.mp4': 'video/mp4', '.webm': 'video/webm',
};

const shadowControl = '/__exhibitos/local-static-shadow/v1';
const shadowManifest = 'static-export-manifest.json';
const exactKeys = (value, names) => value && typeof value === 'object' && !Array.isArray(value)
    && Object.keys(value).length === names.length && names.every(name => Object.hasOwn(value, name));

async function openShadowSource(reader, receipt, evidence, cancelled) {
    if (!exactKeys(evidence, ['version', 'settlement', 'rootIdentity', 'bodySha256'])
        || evidence.version !== 1 || !['complete', 'absent'].includes(evidence.settlement)
        || typeof evidence.bodySha256 !== 'string' || !/^[a-f0-9]{64}$/.test(evidence.bodySha256)) throw Error('viewer');
    const complete = evidence.settlement === 'complete';
    const verify = complete ? reader.verifiedPrivateStaticShadowPublicationSource : reader.verifiedPrivateStaticShadowAbsenceSource;
    if (typeof verify !== 'function') throw Error('viewer');
    const source = await verify({
        sourceDir: receipt.output, rootIdentity: evidence.rootIdentity,
        sourceManifestSha256: receipt.manifestSha256, indexSha256: receipt.indexSha256,
        publicationId: receipt.publicationId, revisionSha256: receipt.revisionSha256,
    }, {cancelled});
    const shadow = source.shadow;
    if (shadow?.manifestSha256 !== receipt.manifestSha256
        || !exactKeys(shadow.source, ['publicationId', 'revisionSha256', 'indexSha256', 'bodySha256'])
        || shadow.source.publicationId !== receipt.publicationId
        || shadow.source.revisionSha256 !== receipt.revisionSha256 || shadow.source.indexSha256 !== receipt.indexSha256
        || shadow.source.bodySha256 !== evidence.bodySha256 || typeof shadow.readManifest !== 'function'
        || (complete && (!Array.isArray(shadow.memberPaths) || typeof shadow.readMember !== 'function'))
        || (!complete && (shadow.memberPaths !== undefined || shadow.readMember !== undefined))) throw Error('viewer');
    const control = Buffer.from(JSON.stringify({version: 1, manifestSha256: shadow.manifestSha256, source: shadow.source}));
    const members = new Set(complete ? shadow.memberPaths : []);
    return {...source, privateRead(url) {
        if (url === shadowControl) return {type: 'application/json', read: () => control};
        if (url === '/' + shadowManifest) return {type: 'application/json', read: shadow.readManifest};
        if (!url?.startsWith('/')) return;
        const member = url.slice(1);
        if (members.has(member)) return {
            type: mediaTypes[extname(member)] ?? 'application/octet-stream', read: () => shadow.readMember(member),
        };
    }};
}

try {
    const [line] = await once(input, 'line');
    const startup = JSON.parse(line);
    const ordinaryShadow = Object.hasOwn(startup, 'ordinaryShadow');
    if (!exactKeys(startup, ordinaryShadow ? ['receipt', 'secret', 'ordinaryShadow'] : ['receipt', 'secret'])) throw Error('viewer');
    const {receipt, secret} = startup;
    if (typeof secret !== 'string' || !/^[a-f0-9]{32}$/.test(secret)) throw Error('viewer');
    const reader = await import(pathToFileURL(process.argv[1]).href);
    const cancelled = () => stopped;
    // Rust supplies private evidence only after opening the exact completed
    // local job. A reader rejection never retries through the legacy reader.
    const source = ordinaryShadow ? await openShadowSource(reader, receipt, startup.ordinaryShadow, cancelled)
        : await reader.localStaticPublicationSource({
        sourceDir: receipt.output, sourceManifestSha256: receipt.manifestSha256,
        indexSha256: receipt.indexSha256, publicationId: receipt.publicationId,
        revisionSha256: receipt.revisionSha256,
    }, {cancelled});
    // Earlier bundled readers expose only the restricted index/data fetcher.
    if (stopped || typeof source.read !== 'function' || !source.entries.has('index.html')) throw Error('viewer');
    let host;
    const cookie = 'exhibitos_preview=' + secret;
    server = createServer({headersTimeout: 5000, requestTimeout: 10000}, async (request, response) => {
        response.setHeader('Cache-Control', 'no-store');
        response.setHeader('Referrer-Policy', 'no-referrer');
        response.setHeader('X-Content-Type-Options', 'nosniff');
        response.setHeader('Content-Security-Policy', "connect-src 'self' blob:; frame-ancestors 'none'; form-action 'none'; base-uri 'none'");
        const signed = request.headers.authorization === 'Bearer ' + secret;
        const bootstrap = signed && request.url === '/index.html' && request.method === 'GET';
        const admitted = request.headers.cookie?.split(/;\s*/).includes(cookie);
        if (stopped || request.headers.host !== host ||
            (request.headers.origin !== undefined && request.headers.origin !== 'http://' + host) ||
            (!signed && !admitted)) {
            response.writeHead(403).end();
            return;
        }
        if (!['GET', 'HEAD'].includes(request.method)) {
            response.writeHead(405, {Allow: 'GET, HEAD'}).end();
            return;
        }
        const path = request.url === '/' ? 'index.html' : request.url?.startsWith('/') ? request.url.slice(1) : undefined;
        const privateMember = source.privateRead?.(request.url);
        if (privateMember && !admitted) {
            response.writeHead(403).end();
            return;
        }
        if (!privateMember && (!source.entries.has(path) || path === shadowManifest
            || path.split('/', 1)[0].toLowerCase() === 'local-static-shadow'
            || (path.endsWith('.html') && path !== 'index.html'))) {
            response.writeHead(404).end();
            return;
        }
        try {
            const bytes = privateMember ? await privateMember.read() : await source.read(path);
            if (stopped) { response.destroy(); return; }
            if (bootstrap) response.setHeader('Set-Cookie', cookie + '; Path=/; HttpOnly; SameSite=Strict');
            const type = privateMember?.type ?? mediaTypes[extname(path)] ?? 'application/octet-stream';
            response.writeHead(200, {'Content-Type': type,
                'Content-Length': bytes.length});
            response.end(request.method === 'HEAD' ? undefined : bytes);
        } catch {
            response.writeHead(409).end();
        }
    });
    server.maxConnections = 12;
    server.listen(0, '127.0.0.1');
    await once(server, 'listening');
    if (stopped) throw Error('viewer');
    const port = server.address().port;
    host = '127.0.0.1:' + port;
    process.stdout.write(String(port) + '\n');
    if (ordinaryShadow) ordinaryPort = port;
} catch {
    close();
    input.close();
    process.exitCode = 1;
}
