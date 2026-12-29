// SPDX-License-Identifier: GPL-2.0-or-later
// SPDX-FileCopyrightText: linic <linic@hotmail.ca>
//
// What a BIOS like the 560Z's would list: the CS4237B's WSS device, without CSC0010.
DefinitionBlock ("", "SSDT", 1, "TEST", "CS4237B", 1)
{
    Scope (\_SB)
    {
        Device (CS00)
        {
            Name (_HID, EisaId ("CSC0000"))
            Name (_UID, One)
            Name (_CRS, ResourceTemplate ()
            {
                IO (Decode16, 0x0534, 0x0534, 0x01, 0x04)
                IO (Decode16, 0x0388, 0x0388, 0x01, 0x04)
                IO (Decode16, 0x0220, 0x0220, 0x01, 0x10)
                IRQNoFlags () {5}
                DMA (Compatibility, NotBusMaster, Transfer8) {1}
                DMA (Compatibility, NotBusMaster, Transfer8) {3}
            })
        }
    }
}
