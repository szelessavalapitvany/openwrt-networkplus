# Network+ for OpenWrt

**Advanced network management, Guest Wi-Fi, Kids Wi-Fi, scheduled access control and WireGuard VPN for OpenWrt.**

Developed by the Szélessáv Foundation as part of the Szélessáv Smart Home project.

[English](#english) | [Magyar](#magyar)

---

# English

## Introduction

Network+ is a free and open-source network management extension for OpenWrt, providing additional networking, access control and security features through the standard LuCI web interface.

The goal is to make advanced network configuration accessible without requiring users to manually modify firewall rules, network interfaces or configuration files.

Network+ operates locally and does not require cloud services, subscriptions or external management platforms.

It can be installed independently on standard OpenWrt systems. Neither the Szélessáv Smart Home firmware nor Domoticz is required.

![Network+ menu](docs/NetworkPlus_menu.png)

## Main features

- Dedicated Network+ menu in LuCI
- Remote access management
- Isolated Guest Wi-Fi
- Separate Kids Wi-Fi networks
- Customizable access profiles
- Weekly access schedules
- Temporary access overrides with countdown
- DNS-based domain filtering
- TCP and UDP port filtering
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

## 2. Guest Wi-Fi

Create a separate wireless network for visitors without providing unrestricted access to the private home network.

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

## 3. Kids Wi-Fi and parental access control

Kids Wi-Fi provides flexible network access management for children through independent wireless networks.

Unlike simple time-based Internet restrictions, Network+ uses configurable access profiles that can control different aspects of network connectivity.

Multiple independent Kids Wi-Fi networks can be created, each with its own wireless settings, weekly schedule and temporary override.

New Kids Wi-Fi networks start with the Full Access profile and a complete weekly schedule.

![Kids Wi-Fi configuration](docs/NetworkPlus_kids.png)

### Access profiles

Network+ includes three built-in access profiles:

| Profile | Default purpose |
|---|---|
| Disabled | Disable wireless access |
| Full Access | Allow unrestricted Internet and local network access, subject to router protection rules |
| Domoticz Only | Provide restricted access intended for local smart home control |

Built-in profiles can be modified. Additional custom profiles can also be created.

Access profiles can control:

- Wi-Fi availability
- Internet access
- Local network access
- DNS-based domain filtering
- TCP and UDP port filtering

![Access profiles](docs/NetworkPlus_kids_profiles.png)

### Domain and port filtering

Domain filtering supports blacklist and whitelist operating modes.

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

This allows users to create profiles for specific applications, services and usage scenarios.

Router administration services remain protected from Kids Wi-Fi access by the Network+ firewall configuration.

![Access profile filtering](docs/NetworkPlus_kids_filter.png)

**Important:** DNS-based domain filtering is not a complete content inspection system. Encrypted DNS, external VPN services and direct IP connections may bypass domain-based restrictions.

### Weekly access schedule

Each Kids Wi-Fi network has its own independent weekly schedule.

Different access profiles can be assigned to different periods throughout the day.

Example:

| Time | Access profile |
|---|---|
| 00:00 | Disabled |
| 07:00 | Full Access |
| 08:00 | Domoticz Only |
| 15:00 | Full Access |
| 20:00 | Restricted Access |
| 22:00 | Disabled |

Restricted Access is an example of a user-defined profile.

Each day can be configured independently. The schedule of the selected day can also be copied to the following days.

The scheduler operates directly on the OpenWrt router, independently of the browser and connected devices.

### Temporary access override

The current access profile can be temporarily overridden without changing the weekly schedule.

For example, unrestricted Internet access can be enabled for an additional 30 minutes.

The interface displays:

- Current override status
- Selected access profile
- Remaining time
- Countdown timer
- Manual cancellation option

After the override expires, the system automatically returns to the weekly schedule.

![Temporary access override](docs/NetworkPlus_kids_override.png)

### Important: configuration processing time

Creating, modifying or deleting a Kids Wi-Fi network is a complex system operation, not simply a change to a web interface setting.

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

An animated progress indicator is displayed in place of the action buttons while the operation is running.

**Do not refresh the page, close the browser, restart the router or repeat the operation while the progress indicator is visible.**

Temporary wireless or network interruptions may occur while the configuration is being applied.

## 4. WireGuard VPN

Network+ includes an integrated WireGuard VPN management interface for secure remote access to the home network.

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

## 5. System requirements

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

## 6. Installation

Before installation, create a backup of your existing OpenWrt configuration.

Connect to the router using SSH as root and execute:

```sh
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
- Kids Wi-Fi DNS management
- WireGuard management scripts
- Initialization services
- Weekly schedule processing through cron
- Hungarian translation files

The Kids Wi-Fi scheduler runs once per minute.

**Important:** Network+ modifies system-level networking components. Installation and initial configuration should preferably be performed through a wired Ethernet connection.

After successful installation, refresh the LuCI interface. The Network+ menu should become available.

## 7. Updating

Run the installation command again to download and install the latest version.

```sh
wget -O /tmp/networkplus-install.sh "https://raw.githubusercontent.com/szelessavalapitvany/openwrt-networkplus/main/install.sh?v=$(date +%s)" && sh /tmp/networkplus-install.sh
```

The installer is designed to preserve existing Network+ configuration during updates.

Creating a configuration backup before updating is recommended.

## 8. Uninstallation

To remove Network+ from the router, execute:

```sh
wget -O /tmp/networkplus-uninstall.sh https://raw.githubusercontent.com/szelessavalapitvany/openwrt-networkplus/main/uninstall.sh && sh /tmp/networkplus-uninstall.sh
```

The uninstaller is designed to remove Network+ managed components, including:

- LuCI menu entries and management interfaces
- Network+ backend scripts
- Network+ services
- Scheduled tasks
- Network+ managed Guest Wi-Fi configuration
- Network+ managed Kids Wi-Fi networks
- Access schedules and profiles
- Network+ managed firewall configuration
- Network+ managed WireGuard configuration

Installed dependency packages are intentionally retained because they may also be used by other OpenWrt applications.

Configuration backups are retained.

**Warning:** Uninstalling Network+ removes its managed networks and VPN configuration. Back up any settings and client configurations you wish to retain.

Uninstallation is not a complete rollback of all system changes.

## 9. Privacy and security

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

## 10. About the project

Network+ is developed by the Szélessáv Foundation as part of the Szélessáv Smart Home project.

Our goal is to develop accessible, independent and open-source solutions for home networking, smart home automation and energy management.

Project website:

https://www.szelessavmuhely.hu/en/

GitHub:

https://github.com/szelessavalapitvany

Bug reports and feature requests:

https://github.com/szelessavalapitvany/openwrt-networkplus/issues

---

# Magyar

## Bemutatás

A Network+ egy ingyenes, nyílt forráskódú OpenWrt-kiegészítő, amely további hálózatkezelési, hozzáférés-szabályozási és biztonsági funkciókkal bővíti a szabványos LuCI kezelőfelületet.

A fejlesztés célja, hogy az összetett hálózati beállítások elvégzéséhez ne legyen szükség a hálózati interfészek, tűzfalszabályok és konfigurációs állományok kézi módosítására.

A Network+ helyben működik, nem igényel felhőszolgáltatást, előfizetést vagy külső felügyeleti platformot.

Önállóan telepíthető hagyományos OpenWrt rendszerre. Használatához sem a Szélessáv Okos Otthon firmware, sem a Domoticz telepítése nem szükséges.

![Hálózat+ menü](docs/NetworkPlus_menu.png)

## Főbb funkciók

- Önálló Hálózat+ menüpont a LuCI kezelőfelületen
- Távoli hozzáférés kezelése
- Elkülönített vendég Wi-Fi hálózat
- Önálló gyermek Wi-Fi hálózatok
- Testreszabható hozzáférési profilok
- Heti hozzáférési időzítés
- Ideiglenes felülbírálás visszaszámlálással
- DNS-alapú domainnév-szűrés
- TCP- és UDP-portszűrés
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

## 2. Vendég Wi-Fi

A funkció lehetővé teszi a látogatók számára egy elkülönített vezeték nélküli hálózat létrehozását anélkül, hogy korlátlan hozzáférést biztosítanánk a belső otthoni hálózathoz.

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

## 3. Gyermek Wi-Fi és szülői felügyelet

A Gyermek Wi-Fi funkció elkülönített vezeték nélküli hálózatokon keresztül teszi lehetővé a gyermekek hálózati hozzáférésének rugalmas szabályozását.

Az egyszerű, időalapú internetletiltással szemben a Network+ konfigurálható hozzáférési profilokat használ, amelyekkel a hálózati hozzáférés különböző elemei önállóan szabályozhatók.

Több egymástól független gyermekhálózat is létrehozható, saját vezeték nélküli beállításokkal, heti időzítéssel és ideiglenes felülbírálással.

Az új gyermekhálózatok a Teljes hozzáférés profillal és teljes heti időzítéssel indulnak.

![Gyermek Wi-Fi](docs/NetworkPlus_kids.png)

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

![Hozzáférési profilok](docs/NetworkPlus_kids_profiles.png)

### Domainnév- és portszűrés

A domainnév-szűrés tiltólistás és engedélyezőlistás üzemmódban használható.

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

Így meghatározott alkalmazásokhoz, szolgáltatásokhoz és felhasználási helyzetekhez külön hozzáférési profilok alakíthatók ki.

A router adminisztrációs szolgáltatásait a Network+ tűzfalkonfigurációja védi a gyermekhálózatok felől érkező hozzáféréssel szemben.

![Hozzáférési profil szűrési beállításai](docs/NetworkPlus_kids_filter.png)

**Fontos:** A DNS-alapú domainnév-szűrés nem teljes körű tartalomszűrés. Titkosított DNS, külső VPN-szolgáltatás vagy közvetlen IP-címes hozzáférés használatával a domainalapú korlátozások megkerülhetők lehetnek.

### Heti időzítés

Minden gyermekhálózathoz önálló heti időzítés tartozik.

A nap különböző időszakaihoz eltérő hozzáférési profilok rendelhetők.

Példa:

| Időpont | Hozzáférési profil |
|---|---|
| 00:00 | Letiltva |
| 07:00 | Teljes hozzáférés |
| 08:00 | Csak Domoticz |
| 15:00 | Teljes hozzáférés |
| 20:00 | Korlátozott hozzáférés |
| 22:00 | Letiltva |

A Korlátozott hozzáférés egy példaként létrehozott egyedi profil.

A hét minden napja külön konfigurálható. A kiválasztott nap időzítése a következő napokra is átmásolható.

Az időzítés közvetlenül az OpenWrt routeren fut, a böngészőtől és a csatlakoztatott eszközöktől függetlenül.

### Ideiglenes felülbírálás

Az aktuális hozzáférési profil a heti időzítés módosítása nélkül, meghatározott időtartamra felülbírálható.

Például további 30 percre engedélyezhető a teljes internet-hozzáférés.

A kezelőfelület megjeleníti:

- A felülbírálás aktuális állapotát
- A kiválasztott hozzáférési profilt
- A hátralévő időt
- A visszaszámlálást
- A felülbírálás megszüntetésének lehetőségét

Az időtartam lejárta után a rendszer automatikusan visszatér a heti időzítés szerinti működéshez.

![Ideiglenes felülbírálás](docs/NetworkPlus_kids_override.png)

### Fontos: a konfigurációs műveletek végrehajtási ideje

A gyermekhálózat létrehozása, módosítása vagy törlése összetett rendszerszintű művelet, nem egyszerűen egy webes beállítás megváltoztatása.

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

A művelet végrehajtása alatt a kezelőfelületen a műveleti gombok helyén animált folyamatjelző jelenik meg.

**Amíg a folyamatjelző látható, ne frissítsük az oldalt, ne zárjuk be a böngészőt, ne indítsuk újra a routert, és ne kezdeményezzük ismét ugyanazt a műveletet.**

A hálózati konfiguráció alkalmazása alatt átmeneti vezeték nélküli vagy hálózati kapcsolatkimaradás is előfordulhat.

## 4. WireGuard VPN

A Network+ integrált WireGuard VPN-kezelőfelületet tartalmaz az otthoni hálózat biztonságos távoli eléréséhez.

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

## 5. Rendszerkövetelmények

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

## 6. Telepítés

Telepítés előtt készítsünk biztonsági mentést a meglévő OpenWrt-konfigurációról.

SSH-n keresztül, root felhasználóként csatlakozzunk a routerhez, majd futtassuk az alábbi parancsot:

```sh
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
- Gyermekhálózatok DNS-kezelése
- WireGuard-kezelő scriptek
- Rendszerindítási szolgáltatások
- Heti időzítést feldolgozó cron-feladat
- Magyar nyelvi állományok

A gyermekhálózatok időzítését feldolgozó program percenként fut.

**Fontos:** A Network+ rendszerszintű hálózati komponenseket módosít. A telepítést és a kezdeti konfigurálást lehetőség szerint vezetékes Ethernet-kapcsolaton keresztül végezzük.

A sikeres telepítés után frissítsük a LuCI kezelőfelületet. A Hálózat+ menüpont elérhetővé válik.

## 7. Frissítés

A legfrissebb változat letöltéséhez és telepítéséhez ismét futtassuk a telepítőparancsot:

```sh
wget -O /tmp/networkplus-install.sh "https://raw.githubusercontent.com/szelessavalapitvany/openwrt-networkplus/main/install.sh?v=$(date +%s)" && sh /tmp/networkplus-install.sh
```

A telepítő kialakítása lehetővé teszi a meglévő Network+ konfiguráció megőrzését frissítés során.

Frissítés előtt ajánlott biztonsági mentést készíteni.

## 8. Eltávolítás

A Network+ eltávolításához futtassuk az alábbi parancsot:

```sh
wget -O /tmp/networkplus-uninstall.sh https://raw.githubusercontent.com/szelessavalapitvany/openwrt-networkplus/main/uninstall.sh && sh /tmp/networkplus-uninstall.sh
```

Az eltávolító a Network+ által kezelt rendszerelemek törlésére szolgál:

- LuCI menüpontok és kezelőfelületek
- Network+ háttérprogramok
- Network+ szolgáltatások
- Ütemezett feladatok
- Network+ által kezelt vendéghálózat
- Network+ által kezelt gyermekhálózatok
- Hozzáférési időzítések és profilok
- Network+ által kezelt tűzfalkonfiguráció
- Network+ által kezelt WireGuard-konfiguráció

A telepített függőségi csomagok szándékosan megmaradnak, mivel más OpenWrt-alkalmazások is használhatják azokat.

A konfigurációs biztonsági mentések szintén megmaradnak.

**Figyelem:** Az eltávolítás törli a Network+ által kezelt hálózatokat és VPN-konfigurációkat. A megőrizni kívánt beállításokról és klienskonfigurációkról előzetesen készítsünk mentést.

Az eltávolítás nem jelenti valamennyi rendszerszintű módosítás teljes visszaállítását.

## 9. Adatvédelem és biztonság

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

## 10. A projektről

A Network+ a Szélessáv Közhasznú Alapítvány fejlesztése, amely a Szélessáv Okos Otthon projekt keretében készül.

Célunk elérhető, független és nyílt forráskódú megoldások fejlesztése az otthoni hálózatkezelés, az okosotthon-automatizálás és az energiagazdálkodás területén.

A projekt weboldala:

https://www.szelessavmuhely.hu/hu/

GitHub:

https://github.com/szelessavalapitvany

Hibabejelentések és fejlesztési javaslatok:

https://github.com/szelessavalapitvany/openwrt-networkplus/issues
