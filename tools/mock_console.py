#!/usr/bin/env python3
"""
虚拟 MA 控台（零依赖，Windows/Mac/Linux 通用）
用途：没有真实 grandMA 设备时，模拟 MA3 OSC(UDP) 与 MA2 Telnet(TCP)，
     在电脑上验证 App 的连接、推子发送、心跳、回传同步全流程。

运行：  python mock_console.py
然后：  平板和电脑连同一个 Wi-Fi，App 里填电脑的局域网 IP。
"""

import socket
import struct
import threading

UDP_PORT = 8000     # 接收 App 发来的 OSC（对应 App 的 remotePort）
FEEDBACK_PORT = 9000  # 向 App 回传状态（对应 App 的 listenPort）
TCP_PORT = 30000    # 接收 MA2 Telnet 命令

# ---------- OSC 简易编解码 ----------
def osc_encode(address, args, tags_override=None):
    def pad(b):
        # OSC 字符串：先补终止符 \0，再对齐到 4 字节
        b += b"\x00"
        return b + b"\x00" * ((4 - len(b) % 4) % 4)
    data = pad(address.encode())
    if tags_override:
        tags = "," + tags_override
    else:
        tags = "," + "".join("i" if isinstance(a, int) else "f" if isinstance(a, float) else "s" for a in args)
    data += pad(tags.encode())
    for a in args:
        if isinstance(a, int):
            data += struct.pack(">i", a)
        elif isinstance(a, float):
            data += struct.pack(">f", a)
        else:
            data += pad(a.encode())
    return data

def osc_decode(data):
    def read_str(buf, off):
        end = buf.find(b"\x00", off)
        s = buf[off:end].decode(errors="ignore")
        off = end + 1
        off += (4 - off % 4) % 4
        return s, off
    try:
        addr, off = read_str(data, 0)
        tags, off = read_str(data, off)
        args = []
        for t in tags[1:]:
            if t == "i":
                args.append(struct.unpack_from(">i", data, off)[0]); off += 4
            elif t == "f":
                args.append(struct.unpack_from(">f", data, off)[0]); off += 4
            elif t == "s":
                s, off = read_str(data, off); args.append(s)
        return addr, args
    except Exception:
        return None, None

# ---------- MA3：OSC over UDP ----------
def udp_server():
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.bind(("0.0.0.0", UDP_PORT))
    print(f"[MA3/OSC] UDP 监听 :{UDP_PORT}，回传 -> App:{FEEDBACK_PORT}")
    app_addr = None
    while True:
        data, addr = sock.recvfrom(4096)
        app_addr = addr
        a, args = osc_decode(data)
        if a is None:
            continue
        print(f"[OSC <-] {a} {args}")
        # 心率/无关消息不回传
        if a.startswith("/ping"):
            continue
        # 官方 Feedback 格式：/13.13.1.6.X  tags=sif  [功能名, 触发类型, 值]
        # 推子 X=201..215 -> 映射 App 的 15 个推子
        if "/Fader" in a and args:
            import re
            m = re.search(r"Fader(\d+)", a)
            if m:
                exe = int(m.group(1))
                val = float(args[0])
                fb = osc_encode(f"/13.13.1.6.{exe}", ["FaderMaster", 3, val], tags_override="sif")
                sock.sendto(fb, (app_addr[0], FEEDBACK_PORT))
                print(f"   └─ Feedback sif: /13.13.1.6.{exe} = {val}")
        elif a == "/cmd":
            print(f"   └─ 命令执行: {args[0] if args else ''}")
        elif "/Encoder" in a and args:
            print(f"   └─ 旋钮执行器: {a} = {args[0]}")

# ---------- MA2：Telnet over TCP ----------
def handle_telnet(conn, addr):
    print(f"[MA2/Telnet] 客户端 {addr} 已连接")
    conn.sendall(b"MA2 Mock Console ready\r\n")
    buf = b""
    logged_in = False
    import re
    while True:
        chunk = conn.recv(1024)
        if not chunk:
            break
        buf += chunk
        while b"\n" in buf:
            line, buf = buf.split(b"\n", 1)
            cmd = line.decode(errors="ignore").strip().rstrip("\r")
            if not cmd:
                continue
            print(f"[TELNET <-] {cmd}")
            # 官方：必须先登录，否则命令被拒
            login = re.match(r'Login\s+"([^"]+)"\s+"([^"]*)"', cmd, re.IGNORECASE)
            if login:
                user, pwd = login.group(1), login.group(2)
                if user.lower() in ("administrator", "admin") and pwd in ("admin", ""):
                    logged_in = True
                    conn.sendall(f"Logged in as User '{user}'\r\n".encode())
                    print(f"   └─ 登录成功: {user}")
                else:
                    conn.sendall(b"Login failed: incorrect password\r\n")
                continue
            if not logged_in:
                conn.sendall(b"Please login !\r\n")
                print("   └─ 拒绝：未登录")
                continue
            conn.sendall(f"OK: {cmd}\r\n".encode())
    conn.close()
    print(f"[MA2/Telnet] {addr} 断开")

def tcp_server():
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind(("0.0.0.0", TCP_PORT))
    s.listen(5)
    print(f"[MA2/Telnet] TCP 监听 :{TCP_PORT}")
    while True:
        conn, addr = s.accept()
        threading.Thread(target=handle_telnet, args=(conn, addr), daemon=True).start()

def local_ip():
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
        s.close()
        return ip
    except Exception:
        return "127.0.0.1"

if __name__ == "__main__":
    print("=" * 56)
    print(" 虚拟 MA 控台已启动 —— 用平板 App 连接下面这个 IP")
    print(f" >>> 在 App 里填写控台 IP: {local_ip()}")
    print(f"     MA3 选 OSC  端口 {UDP_PORT}    | MA2 选 Telnet 端口 {TCP_PORT}")
    print(" 按 Ctrl+C 停止")
    print("=" * 56)
    threading.Thread(target=udp_server, daemon=True).start()
    try:
        tcp_server()
    except KeyboardInterrupt:
        print("\n已停止")
