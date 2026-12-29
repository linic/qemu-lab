#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
"""Join one connection of the guest to a server on this computer.

QEMU starts this for each connection to a guestfwd address
(guestfwd=tcp:ADDRESS:PORT-cmd:relay.py HOST_PORT): what the guest sends
arrives on standard input, and what is written on standard output goes to
the guest.

usage: relay.py HOST_PORT
"""
import os
import socket
import sys
import threading


def guest_to_server(server):
    while data := os.read(0, 65536):
        server.sendall(data)
    server.shutdown(socket.SHUT_WR)


def main():
    with socket.create_connection(("127.0.0.1", int(sys.argv[1]))) as server:
        threading.Thread(target=guest_to_server, args=(server,), daemon=True).start()
        while data := server.recv(65536):
            while data:
                data = data[os.write(1, data):]


if __name__ == "__main__":
    main()
