# Network+ for OpenWrt

**Advanced network management, scheduled access control, parental control, small office network management, Personal Wi-Fi, Guest Wi-Fi and WireGuard VPN.**

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
![OpenWrt](https://img.shields.io/badge/OpenWrt-24.10%20%7C%2025.12-blue)
![Languages](https://img.shields.io/badge/Languages-EN%20%7C%20HU-green)

Developed by the Szélessáv Foundation as part of the Szélessáv Smart Home project.

[English](#english) | [Magyar](#magyar)

---

# English

## Introduction

Network+ is a free and open-source network management extension for OpenWrt, providing advanced networking, scheduled access control and security features through the standard LuCI web interface.

The goal is to make advanced network configuration accessible without requiring users to manually modify firewall rules, network interfaces or configuration files.

Network+ is designed for both residential and small business environments.

Typical applications include:

- Home network management
- Simplified configuration of private Wi-Fi networks
- Parental control
- Scheduled Internet access
- Small office network management
- Employee network access restrictions
- Separate networks for different user groups
- Guest network isolation
- Secure remote access to the local network

Network+ operates locally and does not require cloud services, subscriptions or external management platforms.

It can be installed independently on standard OpenWrt systems. Neither the Szélessáv Smart Home firmware nor Domoticz is required.

![Network+ menu](docs/NetworkPlus_menu.png)

## Main features

- Dedicated Network+ menu in LuCI
- Remote access management
- Simplified Personal Wi-Fi management
- Isolated Guest Wi-Fi
- Multiple independent Managed Wi-Fi networks
- Customizable access profiles
- Weekly access schedules
- Temporary access overrides with countdown
- DNS-based domain filtering
- TCP and UDP port filtering
- Blacklist and whitelist filtering modes
- WireGuard VPN server configuration
- WireGuard client management
- QR-code-based VPN client configuration
- English and Hungarian user interface
- Local operation without cloud dependency

## 1. Remote access

The remote access management interface simplifies the configuration of external access to selected services running on the router.

Supported services:

- LuCI web administration
- SSH administration
- Domoticz, when installed

The application detects the configured service ports and manages the necessary firewall rules.

Domoticz is optional. Its absence does not prevent Network+ from operating.

![Remote access management](docs/NetworkPlus_access.png)

**Security recommendation:** Direct exposure of router administration services to the Internet is not recommended for everyday remote administration. Use WireGuard VPN whenever possible.

## 2. Personal Wi-Fi

The standard OpenWrt wireless configuration offers extensive customization options, but setting up a simple home or office Wi-Fi network can be intimidating for users unfamiliar with network interfaces, firewall zones and wireless device settings.

Personal Wi-Fi provides a simplified alternative for creating and managing ordinary wireless access points connected to the existing local network (LAN), without removing the advanced configuration options available in standard LuCI.

Features include:

- Create, modify and delete Wi-Fi networks directly in a single table, without separate configuration dialogs
- Configurable network name (SSID) and password, with an option to display the password
- Selectable frequency bands, depending on the router's available radios
- Add or remove frequency bands from existing Wi-Fi networks
- Enable or disable individual Wi-Fi networks
- Group interfaces with identical SSID, password, encryption and enabled state into a single row
- Automatically connect new access points to the existing LAN network
- Recognize existing LAN access points, including those created using the standard OpenWrt interface

Personal Wi-Fi uses the existing LAN configuration. It does not create separate network interfaces, IP subnets, DHCP servers or firewall zones. Connected devices are subject to the existing LAN access rules. For isolated visitor access or scheduled restrictions, use Guest Wi-Fi or Managed Wi-Fi instead.

### Scope and limitations

The interface only lists wireless interfaces configured as access points (`mode=ap`) and connected exclusively to the network named `lan` (`network=lan`). If the network association is changed in standard LuCI, the affected interface will no longer be managed through Personal Wi-Fi.

Advanced wireless settings, unsupported encryption modes and disabled physical radios must be configured using the standard OpenWrt wireless interface. Personal Wi-Fi is not intended to replace the full OpenWrt wireless configuration interface.

Applying wireless changes may briefly interrupt existing Wi-Fi connections. Whenever possible, configure the router through a wired Ethernet connection.

Wi-Fi networks created or modified through Personal Wi-Fi are standard OpenWrt wireless configurations and are retained when Network+ is uninstalled.

## 3. Guest Wi-Fi

Create a separate wireless network for visitors without providing unrestricted access to the private home or office network.

Features include:

- Independent SSID and password
- Selectable wireless frequency bands
- Separate network interface
- Separate IP subnet
- DHCP configuration
- Firewall isolation
- Internet access for guests

Network+ automatically manages the required network and firewall configuration.

![Guest Wi-Fi configuration](docs/NetworkPlus_guest.png)

## 4. Managed Wi-Fi

Managed Wi-Fi provides flexible, profile-based network access management through independent wireless networks.

Unlike simple time-based Internet restrictions, Network+ uses configurable access profiles that can control different aspects of network connectivity.

The system can be used for parental control, small office network management, workshops, businesses and educational environments.

Multiple independent Managed Wi-Fi networks can be created, each with its own wireless settings, weekly schedule and temporary override.

New Managed Wi-Fi networks start with the Full Access profile and a complete weekly schedule.

![Managed Wi-Fi configuration](docs/NetworkPlus_kids.png)

### Access profiles

Network+ includes three built-in access profiles:

| Profile | Default purpose |
|---|---|
| Disabled | Disable wireless access |
| Full Access | Allow Internet and local network access, subject to router protection rules |
| Domoticz Only | Provide restricted access intended for local smart home control |

Built-in profiles can be modified. Additional custom profiles can also be created.

Access profiles can control:

- Wi-Fi availability
- Internet access
- Local network access
- DNS-based domain filtering
- TCP and UDP port filtering

Profiles can be reused across multiple Managed Wi-Fi networks.

![Access profiles](docs/NetworkPlus_kids_profiles.png)

### Domain and port filtering

Domain filtering supports blacklist and whitelist operating modes.

Blacklists restrict access to selected domains, while whitelists allow DNS resolution only for permitted domains.

Port filtering supports:

- TCP
- UDP
- TCP and UDP combined
- Individual ports
- Port ranges
- Router destinations
- Local network destinations
- Internet destinations
- Blacklist and whitelist modes

This allows users to create profiles for specific applications, services, user groups and usage scenarios.

Router administration services remain protected from Managed Wi-Fi access by the Network+ firewall configuration.

![Access profile filtering](docs/NetworkPlus_kids_filter.png)

**Important:** DNS-based domain filtering is not a complete content inspection system. Encrypted DNS, external VPN services and direct IP connections may bypass domain-based restrictions.

### Weekly access schedule

Each Managed Wi-Fi network has its own independent weekly schedule.

Different access profiles can be assigned to different periods throughout the day.

The schedule of the selected day can also be copied to the following days.

The scheduler operates directly on the OpenWrt router, independently of the browser and connected devices.

### Example 1: Parental control

A separate wireless network can be created for children, with different access permissions depending on the time of day.

| Time | Access profile |
|---|---|
| 00:00 | Disabled |
| 07:00 | Full Access |
| 08:00 | Domoticz Only |
| 15:00 | Full Access |
| 20:00 | Restricted Access |
| 22:00 | Disabled |

Restricted Access is an example of a user-defined profile with selected domain and port restrictions.

Different schedules can be configured for school days, weekends and holidays.

### Example 2: Small office network management

Managed Wi-Fi can also be used to regulate network access in small offices, businesses and workshops.

For example, access to Facebook, YouTube and other selected online services can be restricted during working hours and enabled during lunch breaks.

| Time | Access profile |
|---|---|
| 00:00 | Disabled |
| 08:00 | Office Access |
| 12:00 | Full Access |
| 13:00 | Office Access |
| 17:00 | Disabled |

The Office Access profile may include a domain blacklist containing selected social media, video streaming and entertainment services.

The actual effectiveness of these restrictions depends on the filtering configuration and the applications used by connected devices.

### Separate networks for different user groups

Multiple Managed Wi-Fi networks can operate simultaneously with independent access profiles and schedules.

For example:

| Network | Intended users |
|---|---|
| Office-Staff | Employees with scheduled Internet restrictions |
| Office-Management | Management with unrestricted Internet access |
| Office-Equipment | Devices requiring access only to selected services |
| Office-Temporary | Temporary users with limited access |

The Guest Wi-Fi feature can additionally provide a separate Internet connection for visitors.

This makes Network+ a practical solution for smaller organizations that do not require a complex enterprise network management platform.

### Temporary access override

The current access profile can be temporarily overridden without changing the weekly schedule.

For example:

- Allow additional Internet access for children.
- Extend office network availability beyond normal working hours.
- Temporarily allow access to otherwise restricted online services.
- Apply a more restrictive access profile when required.

The interface displays:

- Current override status
- Selected access profile
- Remaining time
- Countdown timer
- Manual cancellation option

After the override expires, the system automatically returns to the weekly schedule.

![Temporary access override](docs/NetworkPlus_kids_override.png)

### Important: configuration processing time

Creating, modifying or deleting a Managed Wi-Fi network is a complex system operation, not simply a change to a web interface setting.

Depending on the requested operation, Network+ may need to modify or reload:

- OpenWrt network interfaces
- Wireless network configuration
- Network bridges
- IP subnet configuration
- DHCP services
- DNS services
- Firewall zones
- Firewall forwarding rules
- nftables rules
- Domain filtering configuration
- Port filtering configuration
- Weekly schedules
- Access profiles

These operations may take several tens of seconds, particularly on routers with limited processing power.

An animated progress indicator appears in place of the action buttons while the operation is running.

**Do not refresh the page, close the browser, restart the router or repeat the operation while the progress indicator is visible.**

Temporary wireless or network interruptions may occur while the configuration is being applied.

Whenever possible, use a wired Ethernet connection to configure Managed Wi-Fi networks.

## 5. WireGuard VPN

Network+ includes an integrated WireGuard VPN management interface for secure remote access to the home or office network.

The VPN server can be initialized directly from LuCI.

Features include:

- Configurable VPN subnet
- Configurable UDP listening port
- Automatic server key generation
- Automatic firewall configuration
- Individual client configurations
- Client key and pre-shared key generation
- Client creation and deletion
- Client renaming
- Client activation and deactivation
- QR-code-based mobile device configuration
- Downloadable WireGuard configuration files
- Dynamic DNS integration

![WireGuard VPN management](docs/NetworkPlus_wireguard.png)

The WireGuard server is not automatically initialized during Network+ installation. Users can initialize and configure it when required.

For remote connections, the router must be reachable from the Internet. Dynamic DNS can provide a consistent hostname when the public IP address changes.

If the Internet connection uses CGNAT, additional networking arrangements may be necessary.

## 6. System requirements

Network+ is designed for OpenWrt systems using LuCI and the nftables-based firewall infrastructure.

Target OpenWrt release series:

- OpenWrt 24.10
- OpenWrt 25.12

The installer automatically detects the available package manager:

- `opkg`
- `apk`

Requirements:

- OpenWrt router with LuCI
- Internet connection during installation
- SSH access with root privileges
- Sufficient free storage space
- Compatible OpenWrt package repositories

An initial standalone installation has been tested on an ASUS RT-AC65P running OpenWrt 24.10.5.

Compatibility with every OpenWrt-supported router is not guaranteed.

## 7. Installation

Before installation, create a backup of your existing OpenWrt configuration.

Connect to the router using SSH as root and execute:

```
wget -O /tmp/networkplus-install.sh "https://raw.githubusercontent.com/szelessavalapitvany/openwrt-networkplus/main/install.sh?v=$(date +%s)" && sh /tmp/networkplus-install.sh
```

The installer downloads Network+ directly from this GitHub repository.

It automatically detects the package manager and installs missing dependencies.

### Installed packages

| Package | Purpose |
|---|---|
| `kmod-wireguard` | WireGuard kernel support |
| `wireguard-tools` | WireGuard configuration utilities |
| `luci-proto-wireguard` | LuCI WireGuard protocol support |
| `qrencode` | VPN client QR-code generation |
| `ddns-scripts` | Dynamic DNS services |
| `luci-app-ddns` | Dynamic DNS management interface |
| `jq` | JSON data processing |
| `flock` | Operation locking, if not already available |

Additional dependencies may be installed automatically by the OpenWrt package manager.

Packages already installed on the router do not need to be installed again.

### Installed system components

The installer also adds Network+ specific components:

- LuCI views and menu entries
- LuCI RPC access permissions
- RPC backend scripts
- UCI configuration
- Network management scripts
- Firewall and nftables integration
- Managed Wi-Fi DNS management
- WireGuard management scripts
- Initialization services
- Weekly schedule processing through cron
- Hungarian translation files

The Managed Wi-Fi scheduler runs once per minute.

**Important:** Network+ modifies system-level networking components. Installation and initial configuration should preferably be performed through a wired Ethernet connection.

After successful installation, refresh the LuCI interface. The Network+ menu should become available.

## 8. Updating

Run the installation command again to download and install the latest version.

```
wget -O /tmp/networkplus-install.sh "https://raw.githubusercontent.com/szelessavalapitvany/openwrt-networkplus/main/install.sh?v=$(date +%s)" && sh /tmp/networkplus-install.sh
```

The installer is designed to preserve existing Network+ configuration during updates.

Creating a configuration backup before updating is recommended.

## 9. Uninstallation

To remove Network+ from the router, execute:

```
wget -O /tmp/networkplus-uninstall.sh https://raw.githubusercontent.com/szelessavalapitvany/openwrt-networkplus/main/uninstall.sh && sh /tmp/networkplus-uninstall.sh
```

The uninstaller is designed to remove Network+ managed components, including:

- LuCI menu entries and management interfaces
- Network+ backend scripts
- Network+ services
- Scheduled tasks
- Network+ managed Guest Wi-Fi configuration
- Managed Wi-Fi networks created through Network+
- Access schedules and profiles
- Network+ managed firewall configuration
- Network+ managed WireGuard configuration

Installed dependency packages are intentionally retained because they may also be used by other OpenWrt applications.

Configuration backups are retained.

Personal Wi-Fi networks connected to the LAN are retained, including those created or modified through Network+.

**Warning:** Uninstalling Network+ removes its Guest Wi-Fi and Managed Wi-Fi networks and its VPN configuration. Back up any settings and client configurations you wish to retain.

Uninstallation is not a complete rollback of all system changes.

## 10. Privacy and security

Network+ is designed for local operation.

- No cloud account required
- No subscription required
- No Network+ telemetry service
- No external access control platform
- Local storage of network configuration
- Local processing of weekly schedules
- Local WireGuard key management

Internet access is required for downloading installation files and missing packages. Optional Dynamic DNS services communicate with their configured external providers.

Network+ does not replace regular OpenWrt security updates or responsible network administration.

## 11. Future development

The current Managed Wi-Fi implementation applies access profiles and weekly schedules to separate wireless networks.

Depending on user feedback and demand, future development may extend this functionality to individual wireless and wired devices.

Potential extensions include:

- IP address-based access control
- MAC address-based access control
- Device identification using DHCP hostnames
- Device selection from the DHCP client list
- Custom device groups
- Independent access profiles for individual devices
- Independent weekly schedules for device groups
- Scheduled access control for wired network devices

These features could enable more flexible network management without requiring separate wireless networks for every user group.

These are potential future development directions and are not currently implemented.

Feature requests and suggestions are welcome through GitHub Issues.

## 12. About the project

Network+ is developed by the Szélessáv Foundation as part of the Szélessáv Smart Home project.

Our goal is to develop accessible, independent and open-source solutions for home networking, small business networking, smart home automation and energy management.

Project website:

https://www.szelessavmuhely.hu/en/

GitHub:

https://github.com/szelessavalapitvany

Bug reports and feature requests:

https://github.com/szelessavalapitvany/openwrt-networkplus/issues

## 13. License

Network+ is free and open-source software licensed under the GNU General Public License v3.0 (GPL-3.0).

See the [LICENSE](LICENSE) file for details.

---

# Magyar

## Bemutatás

A Network+ egy ingyenes, nyílt forráskódú OpenWrt-kiegészítő, amely fejlett hálózatkezelési, időzített hozzáférés-szabályozási és biztonsági funkciókkal bővíti a szabványos LuCI kezelőfelületet.

A fejlesztés célja, hogy az összetett hálózati beállítások elvégzéséhez ne legyen szükség a hálózati interfészek, tűzfalszabályok és konfigurációs állományok kézi módosítására.

A Network+ otthoni és kisvállalati környezetben egyaránt alkalmazható.

Jellemző felhasználási területek:

- Otthoni hálózatkezelés
- Saját Wi-Fi-hálózatok egyszerű konfigurálása
- Szülői felügyelet
- Időzített internet-hozzáférés
- Kisebb irodák hálózatkezelése
- Munkatársak hálózati hozzáférésének szabályozása
- Eltérő felhasználói csoportok elkülönített hálózatai
- Vendéghálózatok elkülönítése
- A helyi hálózat biztonságos távoli elérése

A Network+ helyben működik, nem igényel felhőszolgáltatást, előfizetést vagy külső felügyeleti platformot.

Önállóan telepíthető hagyományos OpenWrt rendszerre. Használatához sem a Szélessáv Okos Otthon firmware, sem a Domoticz telepítése nem szükséges.

![Hálózat+ menü](docs/NetworkPlus_menu.png)

## Főbb funkciók

- Önálló Hálózat+ menüpont a LuCI kezelőfelületen
- Távoli hozzáférés kezelése
- Saját Wi-Fi-hálózatok egyszerű kezelése
- Elkülönített vendég Wi-Fi hálózat
- Több független szabályozott Wi-Fi hálózat
- Testreszabható hozzáférési profilok
- Heti hozzáférési időzítés
- Ideiglenes felülbírálás visszaszámlálással
- DNS-alapú domainnév-szűrés
- TCP- és UDP-portszűrés
- Tiltólistás és engedélyezőlistás szűrés
- WireGuard VPN-szerver konfigurálása
- WireGuard-kliensek kezelése
- QR-kódos VPN-kliens konfiguráció
- Angol és magyar nyelvű kezelőfelület
- Felhőfüggetlen, helyi működés

## 1. Távoli hozzáférés

A távoli hozzáférés kezelőfelülete leegyszerűsíti a routeren futó egyes szolgáltatások külső elérésének beállítását.

Támogatott szolgáltatások:

- LuCI webes kezelőfelület
- SSH-hozzáférés
- Domoticz, amennyiben telepítve van

Az alkalmazás felismeri a szolgáltatások konfigurált portjait, és kezeli a szükséges tűzfalszabályokat.

A Domoticz opcionális, hiánya nem akadályozza a Network+ működését.

![Távoli hozzáférés](docs/NetworkPlus_access.png)

**Biztonsági javaslat:** A router adminisztrációs felületeinek közvetlen internetes elérése általános használatra nem ajánlott. Lehetőség szerint használjunk WireGuard VPN-kapcsolatot.

## 2. Saját Wi-Fi

Az OpenWrt gyári vezeték nélküli hálózatkezelő felülete rendkívül sok beállítási lehetőséget biztosít, azonban egy egyszerű otthoni vagy irodai Wi-Fi-hálózat létrehozása is bonyolultnak tűnhet azok számára, akik nem ismerik a hálózati interfészek, a tűzfalzónák és a vezeték nélküli eszközök konfigurálását.

A Saját Wi-Fi funkció egyszerűsített kezelőfelületet biztosít a meglévő helyi hálózathoz (LAN) csatlakozó normál vezeték nélküli hozzáférési pontok létrehozásához és kezeléséhez, anélkül, hogy elvenné a gyári LuCI felület részletes konfigurálási lehetőségeit.

Funkciók:

- Wi-Fi-hálózatok létrehozása, módosítása és törlése egyetlen táblázatban, külön konfigurációs ablakok nélkül
- Beállítható hálózatnév (SSID) és jelszó, a jelszó megjelenítésének lehetőségével
- Kiválasztható frekvenciasávok a router rendelkezésre álló rádióinak megfelelően
- Meglévő Wi-Fi-hálózatok frekvenciasávjainak bővítése és csökkentése
- Az egyes Wi-Fi-hálózatok engedélyezése és letiltása
- Azonos SSID-vel, jelszóval, titkosítással és engedélyezési állapottal rendelkező interfészek összevont megjelenítése egy sorban
- Az új hozzáférési pontok automatikus csatolása a meglévő LAN hálózathoz
- A korábban, akár a gyári OpenWrt felületen létrehozott LAN hozzáférési pontok felismerése

A Saját Wi-Fi a meglévő LAN-konfigurációt használja. Nem hoz létre külön hálózati interfészt, IP-alhálózatot, DHCP-szervert vagy tűzfalzónát. A csatlakozó eszközökre a LAN meglévő hozzáférési szabályai vonatkoznak. A látogatók elkülönítésére vagy időzített hozzáférési korlátozásokhoz a Vendég Wi-Fi, illetve a Szabályozott Wi-Fi használható.

### A funkció hatóköre és korlátai

A kezelőfelület kizárólag a hozzáférési pontként konfigurált (`mode=ap`), közvetlenül és kizárólag a `lan` nevű hálózathoz csatolt (`network=lan`) vezeték nélküli interfészeket listázza. Ha a felhasználó a gyári LuCI felületen megváltoztatja a hálózati csatolást, az érintett interfész a továbbiakban nem kezelhető a Saját Wi-Fi felületén.

A részletes rádióbeállítások, a nem támogatott titkosítási módok és a letiltott fizikai rádiók konfigurálásához a gyári OpenWrt Wi-Fi-kezelőfelületet kell használni. A Saját Wi-Fi nem a teljes OpenWrt vezeték nélküli konfigurációs felület kiváltására készült.

A vezeték nélküli konfiguráció módosítása rövid időre megszakíthatja a meglévő Wi-Fi-kapcsolatokat. A router konfigurálását lehetőség szerint vezetékes Ethernet-kapcsolaton keresztül végezzük.

A Saját Wi-Fi felületén létrehozott vagy módosított hálózatok hagyományos OpenWrt Wi-Fi-konfigurációk, ezért a Network+ eltávolítása után is megmaradnak.

## 3. Vendég Wi-Fi

A funkció lehetővé teszi a látogatók számára egy elkülönített vezeték nélküli hálózat létrehozását anélkül, hogy korlátlan hozzáférést biztosítanánk a belső otthoni vagy irodai hálózathoz.

Funkciók:

- Önálló hálózatnév és jelszó
- Kiválasztható frekvenciasávok
- Elkülönített hálózati interfész
- Önálló IP-alhálózat
- DHCP-konfiguráció
- Tűzfalas elkülönítés
- Internet-hozzáférés a vendégek számára

A Network+ automatikusan kezeli a szükséges hálózati és tűzfalbeállításokat.

![Vendég Wi-Fi](docs/NetworkPlus_guest.png)

## 4. Szabályozott Wi-Fi

A Szabályozott Wi-Fi funkció elkülönített vezeték nélküli hálózatokon keresztül teszi lehetővé a hálózati hozzáférés rugalmas, profilalapú szabályozását.

Az egyszerű, időalapú internetletiltással szemben a Network+ konfigurálható hozzáférési profilokat használ, amelyekkel a hálózati hozzáférés különböző elemei önállóan szabályozhatók.

A rendszer szülői felügyeletre, kisebb irodák, vállalkozások, műhelyek és oktatási környezetek hálózati hozzáférésének kezelésére egyaránt alkalmas.

Több egymástól független szabályozott Wi-Fi hálózat is létrehozható, saját vezeték nélküli beállításokkal, heti időzítéssel és ideiglenes felülbírálással.

Az új szabályozott Wi-Fi hálózatok a Teljes hozzáférés profillal és teljes heti időzítéssel indulnak.

![Szabályozott Wi-Fi](docs/NetworkPlus_kids.png)

### Hozzáférési profilok

A rendszer három beépített hozzáférési profilt tartalmaz:

| Profil | Alapértelmezett rendeltetés |
|---|---|
| Letiltva | Vezeték nélküli hozzáférés letiltása |
| Teljes hozzáférés | Internet és helyi hálózat elérése a router védelmi szabályainak megtartásával |
| Csak Domoticz | Korlátozott hozzáférés, elsősorban az okosotthon vezérléséhez |

A beépített profilok módosíthatók, valamint további egyedi profilok is létrehozhatók.

A hozzáférési profilokkal szabályozható:

- A Wi-Fi hálózat elérhetősége
- Internet-hozzáférés
- Helyi hálózati hozzáférés
- DNS-alapú domainnév-szűrés
- TCP- és UDP-portszűrés

A létrehozott profilok több szabályozott Wi-Fi hálózatban is felhasználhatók.

![Hozzáférési profilok](docs/NetworkPlus_kids_profiles.png)

### Domainnév- és portszűrés

A domainnév-szűrés tiltólistás és engedélyezőlistás üzemmódban használható.

Tiltólistás üzemmódban a meghatározott domainnevek elérése korlátozható, engedélyezőlistás üzemmódban pedig csak a megadott domainnevek DNS-feloldása engedélyezett.

A portszűrés támogatja:

- TCP-protokoll
- UDP-protokoll
- TCP és UDP együttes használata
- Egyedi portok
- Porttartományok
- Router felé irányuló forgalom
- Helyi hálózat felé irányuló forgalom
- Internet felé irányuló forgalom
- Tiltólistás és engedélyezőlistás üzemmód

Így meghatározott alkalmazásokhoz, szolgáltatásokhoz, felhasználói csoportokhoz és felhasználási helyzetekhez külön hozzáférési profilok alakíthatók ki.

A router adminisztrációs szolgáltatásait a Network+ tűzfalkonfigurációja védi a szabályozott Wi-Fi hálózatok felől érkező hozzáféréssel szemben.

![Hozzáférési profil szűrési beállításai](docs/NetworkPlus_kids_filter.png)

**Fontos:** A DNS-alapú domainnév-szűrés nem teljes körű tartalomszűrés. Titkosított DNS, külső VPN-szolgáltatás vagy közvetlen IP-címes hozzáférés használatával a domainalapú korlátozások megkerülhetők lehetnek.

### Heti időzítés

Minden szabályozott Wi-Fi hálózathoz önálló heti időzítés tartozik.

A nap különböző időszakaihoz eltérő hozzáférési profilok rendelhetők.

A kiválasztott nap időzítése a következő napokra is átmásolható.

Az időzítés közvetlenül az OpenWrt routeren fut, a böngészőtől és a csatlakoztatott eszközöktől függetlenül.

### 1. példa: Szülői felügyelet

A gyermekek számára külön vezeték nélküli hálózat hozható létre, amely a napszaktól függően eltérő hozzáférési jogosultságokat biztosít.

| Időpont | Hozzáférési profil |
|---|---|
| 00:00 | Letiltva |
| 07:00 | Teljes hozzáférés |
| 08:00 | Csak Domoticz |
| 15:00 | Teljes hozzáférés |
| 20:00 | Korlátozott hozzáférés |
| 22:00 | Letiltva |

A Korlátozott hozzáférés egy példaként létrehozott egyedi profil, meghatározott domainnév- és portkorlátozásokkal.

Az iskolai napokra, hétvégékre és szünetekre eltérő időzítések állíthatók be.

### 2. példa: Kisvállalati és irodai hálózatkezelés

A Szabályozott Wi-Fi kisebb irodák, vállalkozások és műhelyek hálózati hozzáférésének szabályozására is használható.

Például munkaidőben korlátozható a Facebook, a YouTube és más kiválasztott online szolgáltatások elérése, míg az ebédszünet idejére ezek hozzáférése engedélyezhető.

| Időpont | Hozzáférési profil |
|---|---|
| 00:00 | Letiltva |
| 08:00 | Munkahelyi hozzáférés |
| 12:00 | Teljes hozzáférés |
| 13:00 | Munkahelyi hozzáférés |
| 17:00 | Letiltva |

A Munkahelyi hozzáférés profil tiltólistája tartalmazhatja a kiválasztott közösségi oldalak, videómegosztók és szórakoztató szolgáltatások domainneveit.

A korlátozások tényleges hatékonysága a szűrési konfigurációtól és a csatlakoztatott eszközökön használt alkalmazásoktól függ.

### Elkülönített hálózatok különböző felhasználói csoportok számára

Több szabályozott Wi-Fi hálózat működhet egyidejűleg, egymástól független hozzáférési profilokkal és időzítésekkel.

Például:

| Hálózat | Felhasználói csoport |
|---|---|
| Iroda-Munkatársak | Munkatársak időzített internetkorlátozással |
| Iroda-Vezetőség | Vezetőség korlátozás nélküli internet-hozzáféréssel |
| Iroda-Eszközök | Kizárólag meghatározott szolgáltatásokat igénylő eszközök |
| Iroda-Ideiglenes | Ideiglenes felhasználók korlátozott hozzáféréssel |

A Vendég Wi-Fi funkció emellett külön internet-hozzáférést biztosíthat a látogatók számára.

A Network+ így olyan kisebb szervezetek számára is praktikus megoldás lehet, amelyeknek nincs szükségük összetett nagyvállalati hálózatfelügyeleti rendszerre.

### Ideiglenes felülbírálás

Az aktuális hozzáférési profil a heti időzítés módosítása nélkül, meghatározott időtartamra felülbírálható.

Például:

- További internethasználati idő biztosítása a gyermekek számára.
- Az irodai hálózat elérhetőségének meghosszabbítása túlóra esetén.
- Egyébként korlátozott online szolgáltatások ideiglenes engedélyezése.
- Szükség esetén szigorúbb hozzáférési profil alkalmazása.

A kezelőfelület megjeleníti:

- A felülbírálás aktuális állapotát
- A kiválasztott hozzáférési profilt
- A hátralévő időt
- A visszaszámlálást
- A felülbírálás megszüntetésének lehetőségét

Az időtartam lejárta után a rendszer automatikusan visszatér a heti időzítés szerinti működéshez.

![Ideiglenes felülbírálás](docs/NetworkPlus_kids_override.png)

### Fontos: a konfigurációs műveletek végrehajtási ideje

A szabályozott Wi-Fi hálózat létrehozása, módosítása vagy törlése összetett rendszerszintű művelet, nem egyszerűen egy webes beállítás megváltoztatása.

A Network+ az adott művelettől függően számos OpenWrt rendszerelemet módosíthat, illetve újratölthet:

- Hálózati interfészek
- Vezeték nélküli hálózati konfiguráció
- Hálózati hidak
- IP-alhálózatok
- DHCP-szolgáltatás
- DNS-szolgáltatás
- Tűzfalzónák
- Tűzfal továbbítási szabályai
- nftables-szabályok
- Domainnév-szűrés
- Portszűrés
- Heti időzítések
- Hozzáférési profilok

Ezek végrehajtása akár több tíz másodpercet is igénybe vehet, különösen kisebb teljesítményű routereken.

A művelet végrehajtása alatt a kezelőfelületen a műveleti gombok helyén animált, forgó folyamatjelző jelenik meg.

**Amíg a folyamatjelző látható, ne frissítsük az oldalt, ne zárjuk be a böngészőt, ne indítsuk újra a routert, és ne kezdeményezzük ismét ugyanazt a műveletet.**

A hálózati konfiguráció alkalmazása alatt átmeneti vezeték nélküli vagy hálózati kapcsolatkimaradás is előfordulhat.

A szabályozott Wi-Fi hálózatok konfigurálását lehetőség szerint vezetékes Ethernet-kapcsolaton keresztül végezzük.

## 5. WireGuard VPN

A Network+ integrált WireGuard VPN-kezelőfelületet tartalmaz az otthoni vagy irodai hálózat biztonságos távoli eléréséhez.

A VPN-szerver közvetlenül a LuCI kezelőfelületéről inicializálható.

Funkciók:

- Beállítható VPN-alhálózat
- Beállítható UDP-port
- Automatikus szerverkulcs-generálás
- Automatikus tűzfalkonfiguráció
- Egyedi klienskonfigurációk
- Klienskulcsok és előre megosztott kulcsok generálása
- Kliensek létrehozása és törlése
- Kliensek átnevezése
- Kliensek engedélyezése és letiltása
- Mobiltelefonok QR-kódos konfigurálása
- Letölthető WireGuard-konfigurációs állományok
- Dinamikus DNS-integráció

![WireGuard VPN kezelőfelület](docs/NetworkPlus_wireguard.png)

A WireGuard VPN-szerver a Network+ telepítése során nem kerül automatikusan inicializálásra. A felhasználó szükség esetén a kezelőfelületen hozhatja létre és konfigurálhatja.

A távoli csatlakozáshoz a routernek elérhetőnek kell lennie az internet felől. Változó publikus IP-cím esetén a dinamikus DNS állandó hosztnevet biztosíthat.

Szolgáltatói CGNAT használata esetén további hálózati megoldásra lehet szükség.

## 6. Rendszerkövetelmények

A Network+ LuCI kezelőfelülettel és nftables-alapú tűzfallal rendelkező OpenWrt rendszerekhez készült.

Megcélzott OpenWrt-verziók:

- OpenWrt 24.10
- OpenWrt 25.12

A telepítő automatikusan felismeri a rendelkezésre álló csomagkezelőt:

- `opkg`
- `apk`

A telepítés feltételei:

- OpenWrt router LuCI kezelőfelülettel
- Internetkapcsolat a telepítés során
- Root jogosultságú SSH-hozzáférés
- Megfelelő mennyiségű szabad tárhely
- Kompatibilis OpenWrt csomagtárolók

Az önálló telepítés első tesztelése ASUS RT-AC65P routeren, OpenWrt 24.10.5 rendszerrel történt.

Az OpenWrt által támogatott valamennyi routerrel való kompatibilitás nem garantált.

## 7. Telepítés

Telepítés előtt készítsünk biztonsági mentést a meglévő OpenWrt-konfigurációról.

SSH-n keresztül, root felhasználóként csatlakozzunk a routerhez, majd futtassuk az alábbi parancsot:

```
wget -O /tmp/networkplus-install.sh "https://raw.githubusercontent.com/szelessavalapitvany/openwrt-networkplus/main/install.sh?v=$(date +%s)" && sh /tmp/networkplus-install.sh
```

A telepítő közvetlenül ebből a GitHub repositoryból tölti le a Network+ állományait.

Automatikusan felismeri a csomagkezelőt, és telepíti a hiányzó függőségeket.

### Telepített csomagok

| Csomag | Rendeltetés |
|---|---|
| `kmod-wireguard` | WireGuard kernelmodul |
| `wireguard-tools` | WireGuard konfigurációs segédprogramok |
| `luci-proto-wireguard` | LuCI WireGuard-protokoll támogatása |
| `qrencode` | VPN-kliens QR-kód generálása |
| `ddns-scripts` | Dinamikus DNS-szolgáltatás |
| `luci-app-ddns` | Dinamikus DNS kezelőfelület |
| `jq` | JSON-adatok feldolgozása |
| `flock` | Párhuzamos műveletek zárolása, ha még nem áll rendelkezésre |

Az OpenWrt csomagkezelője további szükséges függőségeket is telepíthet.

A már telepített csomagokat nem szükséges újratelepíteni.

### Telepített rendszerelemek

A telepítő a Network+ saját rendszerelemeit is elhelyezi:

- LuCI kezelőfelületek és menüpontok
- LuCI RPC-hozzáférési jogosultságok
- RPC háttérprogramok
- UCI-konfiguráció
- Hálózatkezelő scriptek
- Tűzfal- és nftables-integráció
- Szabályozott Wi-Fi hálózatok DNS-kezelése
- WireGuard-kezelő scriptek
- Rendszerindítási szolgáltatások
- Heti időzítést feldolgozó cron-feladat
- Magyar nyelvi állományok

A szabályozott Wi-Fi hálózatok időzítését feldolgozó program percenként fut.

**Fontos:** A Network+ rendszerszintű hálózati komponenseket módosít. A telepítést és a kezdeti konfigurálást lehetőség szerint vezetékes Ethernet-kapcsolaton keresztül végezzük.

A sikeres telepítés után frissítsük a LuCI kezelőfelületet. A Hálózat+ menüpont elérhetővé válik.

## 8. Frissítés

A legfrissebb változat letöltéséhez és telepítéséhez ismét futtassuk a telepítőparancsot:

```
wget -O /tmp/networkplus-install.sh "https://raw.githubusercontent.com/szelessavalapitvany/openwrt-networkplus/main/install.sh?v=$(date +%s)" && sh /tmp/networkplus-install.sh
```

A telepítő kialakítása lehetővé teszi a meglévő Network+ konfiguráció megőrzését frissítés során.

Frissítés előtt ajánlott biztonsági mentést készíteni.

## 9. Eltávolítás

A Network+ eltávolításához futtassuk az alábbi parancsot:

```
wget -O /tmp/networkplus-uninstall.sh https://raw.githubusercontent.com/szelessavalapitvany/openwrt-networkplus/main/uninstall.sh && sh /tmp/networkplus-uninstall.sh
```

Az eltávolító a Network+ által kezelt rendszerelemek törlésére szolgál:

- LuCI menüpontok és kezelőfelületek
- Network+ háttérprogramok
- Network+ szolgáltatások
- Ütemezett feladatok
- Network+ által kezelt vendéghálózat
- Network+ által kezelt szabályozott Wi-Fi hálózatok
- Hozzáférési időzítések és profilok
- Network+ által kezelt tűzfalkonfiguráció
- Network+ által kezelt WireGuard-konfiguráció

A telepített függőségi csomagok szándékosan megmaradnak, mivel más OpenWrt-alkalmazások is használhatják azokat.

A konfigurációs biztonsági mentések szintén megmaradnak.

A LAN-hoz csatolt Saját Wi-Fi hálózatok megmaradnak, beleértve a Network+ felületén létrehozott vagy módosított hálózatokat is.

**Figyelem:** Az eltávolítás törli a Network+ által kezelt vendéghálózatokat, szabályozott Wi-Fi hálózatokat és VPN-konfigurációkat. A megőrizni kívánt beállításokról és klienskonfigurációkról előzetesen készítsünk mentést.

Az eltávolítás nem jelenti valamennyi rendszerszintű módosítás teljes visszaállítását.

## 10. Adatvédelem és biztonság

A Network+ helyi működésre készült.

- Nem igényel felhőalapú felhasználói fiókot
- Nem igényel előfizetést
- Nem használ Network+ telemetriai szolgáltatást
- Nem igényel külső hozzáférés-szabályozási platformot
- Helyben tárolja a hálózati konfigurációt
- Helyben dolgozza fel a heti időzítéseket
- Helyben kezeli a WireGuard-kulcsokat

A telepítési állományok és a hiányzó csomagok letöltéséhez internetkapcsolat szükséges. Az opcionálisan használt dinamikus DNS-szolgáltatás kommunikál a konfigurált külső szolgáltatóval.

A Network+ nem helyettesíti a rendszeres OpenWrt biztonsági frissítéseket és a megfelelő hálózati adminisztrációt.

## 11. További fejlesztési lehetőségek

A Szabályozott Wi-Fi jelenlegi megvalósítása elkülönített vezeték nélküli hálózatokhoz rendel hozzáférési profilokat és heti időzítéseket.

A felhasználói visszajelzések és igények függvényében a későbbi fejlesztések ezt a funkcionalitást az egyedi vezeték nélküli és vezetékes hálózati eszközökre is kiterjeszthetik.

Lehetséges fejlesztési irányok:

- IP-cím alapú hozzáférés-szabályozás
- MAC-cím alapú hozzáférés-szabályozás
- Eszközök azonosítása DHCP-gépnév alapján
- Eszközök kiválasztása a DHCP-klienslistából
- Egyedi eszközcsoportok létrehozása
- Önálló hozzáférési profilok egyedi eszközök számára
- Önálló heti időzítés eszközcsoportok számára
- Vezetékes hálózati eszközök időzített hozzáférés-szabályozása

Ezek a funkciók lehetővé tehetnék a hálózati hozzáférés még rugalmasabb kezelését anélkül, hogy minden felhasználói csoport számára külön vezeték nélküli hálózatot kellene létrehozni.

A felsorolt funkciók lehetséges jövőbeli fejlesztési irányok, a jelenlegi változatban még nem érhetők el.

A fejlesztési javaslatokat és felhasználói igényeket a GitHub Issues felületén várjuk.

## 12. A projektről

A Network+ a Szélessáv Közhasznú Alapítvány fejlesztése, amely a Szélessáv Okos Otthon projekt keretében készül.

Célunk elérhető, független és nyílt forráskódú megoldások fejlesztése az otthoni és kisvállalati hálózatkezelés, az okosotthon-automatizálás és az energiagazdálkodás területén.

A projekt weboldala:

https://www.szelessavmuhely.hu/hu/

GitHub:

https://github.com/szelessavalapitvany

Hibabejelentések és fejlesztési javaslatok:

https://github.com/szelessavalapitvany/openwrt-networkplus/issues

## 13. Licenc

A Network+ ingyenes, nyílt forráskódú szoftver, amely a GNU General Public License v3.0 (GPL-3.0) licenc feltételei szerint használható, módosítható és terjeszthető.

A részletes licencfeltételeket a [LICENSE](LICENSE) állomány tartalmazza.
