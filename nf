PacketSniffer v5 - STRUCT / BOOL / RESERVED / CONTRIBUTORS (bu guncellemede eklenen yorum satirlari cikarildi)
YENI: ConfirmDialog.qml, StructLibraryDialog.qml (CMake QML_FILES'a ekle)
  src/RuleManager.h (99 satir)
  src/RuleManager.cpp (380 satir)
  src/capturecontroller.h (173 satir)
  src/capturecontroller.cpp (1093 satir)
  qml/Main.qml (672 satir)
  qml/components/RuleManagerPanel.qml (1963 satir)
  qml/components/VariableTrackerPanel.qml (467 satir)
  qml/components/PacketInspectorPanel.qml (446 satir)
  qml/components/HelpDialog.qml (473 satir)
  qml/components/AppMenuBar.qml (557 satir)
  qml/components/ConfirmDialog.qml (58 satir)
  qml/components/StructLibraryDialog.qml (139 satir)

================================================================================
== src/RuleManager.h  (99 satir)
================================================================================


#ifndef RULEMANAGER_H
#define RULEMANAGER_H

#pragma once

#include <QObject>
#include <QString>
#include <QList>
#include <QJsonArray>
#include <QJsonObject>
#include <QUrl>

//variable struct.
struct FieldDescriptor
{
    QString mTypeName;
    QString mVarName;
    int mByteSize = 0;
    QString mGroupName;
};

// rule struct
struct CaptureRule
{
    QString mRuleName;
    bool mIsActive = false;
    bool mIsFixedLength = true;
    bool mIsLittleEndian = true;
    bool mAllowUdp = true;
    bool mAllowTcp = true;
    QString mSrcIp;
    QString mDestIp;
    QString mSrcPort;
    QString mDestPort;
    int mExpectedSize = 0;
    QList<FieldDescriptor> mSchemeVariables;
};

class RuleManager : public QObject
{
    Q_OBJECT
    // Su an kullanilan kural dosyasinin tam yolu (File > Rules File penceresinde gosterilir)
    Q_PROPERTY(QString currentRulesFile READ rulesFilePath NOTIFY rulesFilePathChanged)
    // Kullanici baska bir konum secmediyse true
    Q_PROPERTY(bool isDefaultRulesFile READ isDefaultRulesFile NOTIFY rulesFilePathChanged)
    Q_PROPERTY(QJsonArray structLibrary READ structLibrary NOTIFY structLibraryChanged)
public:
    explicit RuleManager(QObject* pParent = nullptr);

    //QMLden json array olarak alınıp structlara çevirecek.
    Q_INVOKABLE void syncRulesFromJson(const QJsonArray& pRulesArray);

    //Appdataya Rule Structlarını json olarak kaydedecek her main initde okunacak
    Q_INVOKABLE bool saveRules(const QJsonArray& pRulesArray);
    Q_INVOKABLE QJsonArray loadSavedRules();

    Q_INVOKABLE QString rulesFilePath() const;
    // Varsayilan konum: C:/Users/<kullanici>/AppData/Roaming/PacketSniffer/rules.json
    Q_INVOKABLE QString defaultRulesFilePath() const;
    bool isDefaultRulesFile() const;

    // --- Kural dosyasinin konumunu degistirme (File > Rules File) ---
    // Mevcut kurallari secilen yeni dosyaya yazar ve bundan sonra o dosyayi kullanir.
    Q_INVOKABLE bool moveRulesTo(const QUrl& pFile, const QJsonArray& pRulesArray);
    // Var olan bir kural dosyasini kullanmaya baslar. Kurallar QML'de yeniden yuklenmeli.
    Q_INVOKABLE bool useRulesFile(const QUrl& pFile);
    // Varsayilan konuma geri doner. Kurallar QML'de yeniden yuklenmeli.
    Q_INVOKABLE void resetRulesFilePath();
    // Kural dosyasinin bulundugu klasor (Qt.openUrlExternally ile acmak icin)
    Q_INVOKABLE QUrl rulesFolderUrl() const;

    const QList<CaptureRule>& getActiveRules() const;

    QJsonArray structLibrary() const;
    Q_INVOKABLE bool structExists(const QString& pName) const;
    Q_INVOKABLE bool saveStructToLibrary(const QJsonObject& pStruct);
    Q_INVOKABLE bool deleteStructFromLibrary(const QString& pName);

signals:
    void rulesFilePathChanged();
    void structLibraryChanged();

private:
    QJsonArray loadDefaultRules() const;
    // Secilen konumu kaydeder (bos = varsayilan konum)
    void setRulesFilePath(const QString& pPath);

    QString structLibraryPath() const;
    void loadStructLibrary();
    bool writeStructLibrary();

    QList<CaptureRule> mRules;
    QList<CaptureRule> mActiveRules;
    QString mRulesFilePath;   // bos ise varsayilan konum kullanilir
    QJsonArray mStructLibrary;
};

#endif


================================================================================
== src/RuleManager.cpp  (380 satir)
================================================================================

#include "RuleManager.h"
#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>

namespace
{
// Flow kayıtları import edilirken format sıkıntısı olmasın diye rule versiyon eklendi
//TODO: rule versiyona göre import uyarisi ekle capturecontrollera
constexpr int kRulesFileVersion = 1;

// Kullanicinin sectigi kural dosyasi yolu bu anahtarla saklanir (main.cpp'deki organizasyon altinda)
const char* kRulesPathKey = "rules/filePath";

constexpr int kStructFileVersion = 1;

FieldDescriptor fieldFromJson(const QJsonObject& pVarObj, const QString& pGroupName)
{
    FieldDescriptor tField;
    tField.mTypeName = pVarObj["typeName"].toString();
    tField.mVarName = pVarObj["varName"].toString();
    tField.mByteSize = pVarObj["byteSize"].toInt();
    tField.mGroupName = pGroupName;
    return tField;
}
}

RuleManager::RuleManager(QObject* pParent)
    : QObject(pParent)
{
    // Daha once baska bir konum secildiyse onu kullan
    mRulesFilePath = QSettings().value(kRulesPathKey).toString();
    loadStructLibrary();
}

void RuleManager::syncRulesFromJson(const QJsonArray& pRulesArray)
{
    //Eskiyi sil json arrayi dön, json obj->CaptureRule obj
    mRules.clear();
    mActiveRules.clear();

    for (int tIndex = 0; tIndex < pRulesArray.size(); ++tIndex)
    {
        QJsonObject tRuleObj = pRulesArray[tIndex].toObject();

        CaptureRule tRule;
        tRule.mRuleName = tRuleObj["ruleName"].toString();
        tRule.mIsActive = tRuleObj["isActive"].toBool(false);
        tRule.mIsFixedLength = tRuleObj["isFixedLength"].toBool(true);
        tRule.mIsLittleEndian = tRuleObj["isLittleEndian"].toBool(true);
        tRule.mAllowUdp = tRuleObj["allowUdp"].toBool(true);
        tRule.mAllowTcp = tRuleObj["allowTcp"].toBool(true);
        tRule.mSrcIp = tRuleObj["srcIp"].toString().trimmed();
        tRule.mDestIp = tRuleObj["destIp"].toString().trimmed();
        tRule.mSrcPort = tRuleObj["srcPort"].toString().trimmed();
        tRule.mDestPort = tRuleObj["destPort"].toString().trimmed();
        tRule.mExpectedSize = tRuleObj["expectedSize"].toInt();

        QJsonArray tSchemeArray = tRuleObj["schemeVariables"].toArray();
        for (int tVarIndex = 0; tVarIndex < tSchemeArray.size(); ++tVarIndex)
        {
            QJsonObject tVarObj = tSchemeArray[tVarIndex].toObject();

            if (tVarObj["kind"].toString() == "struct")
            {
                const QString tGroupName = tVarObj["structName"].toString();
                const QJsonArray tFields = tVarObj["fields"].toArray();
                for (const QJsonValue& tFieldVal : tFields)
                {
                    tRule.mSchemeVariables.append(fieldFromJson(tFieldVal.toObject(), tGroupName));
                }
            }
            else
            {
                tRule.mSchemeVariables.append(fieldFromJson(tVarObj, QString()));
            }
        }

        mRules.append(tRule);
        if (tRule.mIsActive)
        {
            mActiveRules.append(tRule);
        }
    }
}

const QList<CaptureRule>& RuleManager::getActiveRules() const
{
    return mActiveRules;
}

QJsonArray RuleManager::loadDefaultRules() const
{
    static const char* kCandidates[] = {
        ":/qt/qml/PacketSniffer/Assets/default_rules.json",
        ":/PacketSniffer/Assets/default_rules.json"
    };
    for (const char* tPath : kCandidates)
    {
        QFile tFile(tPath);
        if (!tFile.open(QIODevice::ReadOnly))
        {
            continue;
        }
        const QJsonDocument tDoc = QJsonDocument::fromJson(tFile.readAll());
        if (tDoc.isObject())
        {
            return tDoc.object().value("rules").toArray();
        }
        if (tDoc.isArray())
        {
            return tDoc.array();
        }
        qWarning() << "default_rules.json is invalid";
        return QJsonArray();
    }
    qWarning() << "default_rules.json not found";
    return QJsonArray();
}

QString RuleManager::defaultRulesFilePath() const
{
    // C:/Users/<kullanici>/AppData/Roaming/PacketSniffer/rules.json
    const QString tDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    return QDir(tDir).filePath("rules.json");
}

QString RuleManager::rulesFilePath() const
{
    // Kullanici baska bir konum secmediyse varsayilan konum
    return mRulesFilePath.isEmpty() ? defaultRulesFilePath() : mRulesFilePath;
}

bool RuleManager::isDefaultRulesFile() const
{
    return mRulesFilePath.isEmpty();
}

void RuleManager::setRulesFilePath(const QString& pPath)
{
    // Varsayilan konum secildiyse bos sakla ki AppData yolu degisirse de dogru kalsin
    const QString tPath = (QDir::cleanPath(pPath) == QDir::cleanPath(defaultRulesFilePath())) ? QString() : pPath;
    if (tPath == mRulesFilePath)
    {
        return;
    }
    mRulesFilePath = tPath;

    QSettings tSettings;
    if (mRulesFilePath.isEmpty())
    {
        tSettings.remove(kRulesPathKey);
    }
    else
    {
        tSettings.setValue(kRulesPathKey, mRulesFilePath);
    }
    emit rulesFilePathChanged();
}

bool RuleManager::moveRulesTo(const QUrl& pFile, const QJsonArray& pRulesArray)
{
    const QString tPath = pFile.toLocalFile();
    if (tPath.isEmpty())
    {
        return false;
    }

    // Once yeni yere yaz, basariliysa yeni yolu kullanmaya basla. Basarisizsa eski yol kalir.
    const QString tOldPath = mRulesFilePath;
    mRulesFilePath = tPath;
    if (!saveRules(pRulesArray))
    {
        mRulesFilePath = tOldPath;
        return false;
    }
    mRulesFilePath = tOldPath;
    setRulesFilePath(tPath);
    return true;
}

bool RuleManager::useRulesFile(const QUrl& pFile)
{
    const QString tPath = pFile.toLocalFile();
    if (tPath.isEmpty() || !QFile::exists(tPath))
    {
        qWarning() << "[Rules] File does not exist:" << tPath;
        return false;
    }
    setRulesFilePath(tPath);
    return true;
}

void RuleManager::resetRulesFilePath()
{
    setRulesFilePath(QString());
}

QUrl RuleManager::rulesFolderUrl() const
{
    return QUrl::fromLocalFile(QFileInfo(rulesFilePath()).absolutePath());
}

bool RuleManager::saveRules(const QJsonArray& pRulesArray)
{
    const QString tPath = rulesFilePath();
    if (!QDir().mkpath(QFileInfo(tPath).absolutePath()))
    {
        qWarning() << "[Rules] Could not create folder for" << tPath;
        return false;
    }

    QJsonObject tRoot;
    tRoot["version"] = kRulesFileVersion;
    tRoot["rules"] = pRulesArray;

    // önce qsave file gecici yaz
    QSaveFile tFile(tPath);
    if (!tFile.open(QIODevice::WriteOnly))
    {
        qWarning() << "[Rules] Could not open" << tPath << tFile.errorString();
        return false;
    }
    tFile.write(QJsonDocument(tRoot).toJson(QJsonDocument::Indented));
    if (!tFile.commit())
    {
        qWarning() << "[Rules] Could not save" << tPath << tFile.errorString();
        return false;
    }
    return true;
}

QJsonArray RuleManager::loadSavedRules()
{
    const QString tPath = rulesFilePath();
    QFile tFile(tPath);
    if (!tFile.exists())
    {
        return loadDefaultRules();
    }
    if (!tFile.open(QIODevice::ReadOnly))
    {
        qWarning() << "[Rules] Could not read" << tPath << tFile.errorString();
        return QJsonArray();
    }

    QJsonParseError tErr;
    const QJsonDocument tDoc = QJsonDocument::fromJson(tFile.readAll(), &tErr);
    tFile.close();

    if (tErr.error != QJsonParseError::NoError || !tDoc.isObject())
    {
        const QString tBackup = tPath + ".bad";
        QFile::remove(tBackup);
        QFile::rename(tPath, tBackup);
        qWarning() << "[Rules] rules.json is invalid (" << tErr.errorString() << "), moved to" << tBackup;
        return QJsonArray();
    }

    return tDoc.object().value("rules").toArray();
}

QString RuleManager::structLibraryPath() const
{
    return QFileInfo(defaultRulesFilePath()).absoluteDir().filePath("structs.json");
}

void RuleManager::loadStructLibrary()
{
    mStructLibrary = QJsonArray();
    QFile tFile(structLibraryPath());
    if (!tFile.exists() || !tFile.open(QIODevice::ReadOnly))
    {
        return;
    }
    const QJsonDocument tDoc = QJsonDocument::fromJson(tFile.readAll());
    if (tDoc.isObject())
    {
        mStructLibrary = tDoc.object().value("structs").toArray();
    }
    else
    {
        qWarning() << "[Structs] structs.json is invalid";
    }
}

bool RuleManager::writeStructLibrary()
{
    const QString tPath = structLibraryPath();
    if (!QDir().mkpath(QFileInfo(tPath).absolutePath()))
    {
        return false;
    }
    QJsonObject tRoot;
    tRoot["version"] = kStructFileVersion;
    tRoot["structs"] = mStructLibrary;

    QSaveFile tFile(tPath);
    if (!tFile.open(QIODevice::WriteOnly))
    {
        qWarning() << "[Structs] Could not open" << tPath << tFile.errorString();
        return false;
    }
    tFile.write(QJsonDocument(tRoot).toJson(QJsonDocument::Indented));
    if (!tFile.commit())
    {
        qWarning() << "[Structs] Could not save" << tPath << tFile.errorString();
        return false;
    }
    return true;
}

QJsonArray RuleManager::structLibrary() const
{
    return mStructLibrary;
}

bool RuleManager::structExists(const QString& pName) const
{
    for (const QJsonValue& tVal : mStructLibrary)
    {
        if (tVal.toObject().value("structName").toString() == pName)
        {
            return true;
        }
    }
    return false;
}

bool RuleManager::saveStructToLibrary(const QJsonObject& pStruct)
{
    const QString tName = pStruct.value("structName").toString().trimmed();
    if (tName.isEmpty())
    {
        return false;
    }

    QJsonObject tEntry;
    tEntry["structName"] = tName;
    tEntry["fields"] = pStruct.value("fields").toArray();

    bool tReplaced = false;
    for (int i = 0; i < mStructLibrary.size(); ++i)
    {
        if (mStructLibrary[i].toObject().value("structName").toString() == tName)
        {
            mStructLibrary[i] = tEntry;
            tReplaced = true;
            break;
        }
    }
    if (!tReplaced)
    {
        mStructLibrary.append(tEntry);
    }

    const bool tOk = writeStructLibrary();
    emit structLibraryChanged();
    return tOk;
}

bool RuleManager::deleteStructFromLibrary(const QString& pName)
{
    for (int i = 0; i < mStructLibrary.size(); ++i)
    {
        if (mStructLibrary[i].toObject().value("structName").toString() == pName)
        {
            mStructLibrary.removeAt(i);
            const bool tOk = writeStructLibrary();
            emit structLibraryChanged();
            return tOk;
        }
    }
    return false;
}


================================================================================
== src/capturecontroller.h  (173 satir)
================================================================================

#ifndef CAPTURECONTROLLER_H
#define CAPTURECONTROLLER_H

#pragma once

#include <QAbstractListModel>
#include <QRegularExpression>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>
#include <QThread>
#include "packetcaptureworker.h"
#include "RuleManager.h"

// Parse edilmis tek bir degisken (kural semasina gore).
struct ParsedField {
    QString mName;
    QString mType;
    QString mValue;
    QString mGroup;
};

// Tabloda tutulan paket. Ham veri QByteArray olarak (kompakt) saklanir,
// QML'in ihtiyaci olan QVariantList sadece istendiginde uretilir.
// Paket, ISLENDIGI ANDAKI kural sonucunu (durum, parse edilen alanlar, kural bilgisi) tasir;
// kurallar sonradan degisse de bu sonuc degismez (Reprocess ile bilerek yenilenir).
struct DisplayPacket {
    int mIdx = 0;
    int mRawId = 0;
    CapturedPacket mCaptured;   // yakalanan ham paket (reprocess / export icin)
    QString mSrc;               // "ip:port"
    QString mDest;              // "ip:port"
    int mLength = 0;
    int mExpectedLength = 0;
    bool mIsMismatch = false;
    bool mIsFixedLength = false;
    bool mIsLittleEndian = true;
    QString mStateText;         // OK, Mismatch, Corrupted
    QString mRuleName;          // eslesen kural
    QList<ParsedField> mParsedFields; // Fix size ise var
    bool mIsImported = false;   // JSON'dan ice aktarildi
    bool mIsReprocessed = false;// Reprocess ile guncel kurallarla yeniden islendi
};

// Filtre cubugundaki "<kolon> <deger>" sorgusunun ayristirilmis hali.
struct DisplayFilter {
    enum Column { None, Index, Time, Src, Dest, Proto, Length, State, Rule };
    Column mColumn = None;
    bool mNegate = false;         // "!deger" ya da "!=" ile
    QString mOp;                  // = > < >= <=  (metin kolonlarinda < > alfabetik)
    qint64 mNumber = 0;           // sayisal kolonlar icin
    QString mText;                // metin kolonlari icin (kucuk harf)
    QRegularExpression mPattern;  // * ve ? iceren metinler icin
    bool mUsePattern = false;
};

class CaptureController : public QAbstractListModel {
    Q_OBJECT
    // Her kuralin SON eslesen paketinden cikan degisken degerleri (sema sirasiyla)
    Q_PROPERTY(QVariantMap lastValues READ lastValues NOTIFY lastValuesChanged)
    Q_PROPERTY(int totalCount READ totalCount NOTIFY countsChanged)
    Q_PROPERTY(int visibleCount READ visibleCount NOTIFY countsChanged)
    Q_PROPERTY(QString activeFilter READ activeFilter NOTIFY activeFilterChanged)
public:
    enum PacketRoles {
        IdxRole = Qt::UserRole + 1,
        TimeRole,ProtocolRole ,SrcRole, DestRole, LengthRole, ExpectedLengthRole,
        IsMismatchRole,IsFixedLengthRole, StateTextRole, RawBytesRole, ParsedFieldsRole, RawIdRole,
        RuleNameRole, IsImportedRole, IsReprocessedRole
    };

    // Bellekte tutulacak en fazla paket sayisi; asilinca en eskiler silinir.
    static constexpr int kMaxStoredPackets = 100000;

    explicit CaptureController(RuleManager* pRuleManager, QObject* pParent = nullptr);
    ~CaptureController() override;

    int rowCount(const QModelIndex& parent = QModelIndex()) const override;
    QVariant data(const QModelIndex& index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    int totalCount() const { return mAllPackets.count(); }
    int visibleCount() const { return mDisplayPackets.count(); }
    QString activeFilter() const { return mFilterText; }

    Q_INVOKABLE QVariantList getNetworkAdapters();

    // --- Settings > gorunum filtreleri ---
    // Hicbiri secili degilse her sey gorunur. Birden fazla seciliyse
    // secilen durumlardan HERHANGI BIRINE uyan paketler gorunur (VEYA mantigi).
    Q_INVOKABLE void setShowMismatchesOnly(bool pShow);
    Q_INVOKABLE void setShowOkOnly(bool pShow);
    Q_INVOKABLE void setShowCorruptedOnly(bool pShow);

    // --- Settings > Activate Checksum Control ---
    // Yakalamada: sadece bundan sonra gelen paketleri etkiler. Reprocess'te de dikkate alinir.
    Q_INVOKABLE void setChecksumEnabled(bool pEnabled);

    Q_INVOKABLE void startCapture(const QString& pDeviceId);
    Q_INVOKABLE void stopCapture();
    Q_INVOKABLE void clearPackets();

    // --- Filtre cubugu ---
    // Sorguyu uygular. Hata varsa hata mesajini doner ve mevcut filtreyi DEGISTIRMEZ.
    // Bos sorgu filtreyi kaldirir.
    Q_INVOKABLE QString applyDisplayFilter(const QString& pQuery);
    // Sorguyu uygulamadan dogrular (yazarken kirmizi/yesil gostermek icin).
    Q_INVOKABLE QString validateDisplayFilter(const QString& pQuery) const;
    // "help" paneli icin [{query, definition}] listesi
    Q_INVOKABLE QVariantList filterHelp() const;

    // --- Reprocess ---
    // rawId'si verilen paketi O ANKI aktif kurallarla yeniden isler.
    // Donus: { ok: bool, message: string, packet: map }
    Q_INVOKABLE QVariantMap reprocessPacket(int pRawId);

    // --- Flow JSON ---
    // Donus: { ok: bool, message: string, count: int }
    Q_INVOKABLE QVariantMap exportFlow(const QUrl& pFile, bool pOnlyVisible);
    // Donus: { ok: bool, message: string, count: int, skipped: int }
    Q_INVOKABLE QVariantMap importFlow(const QUrl& pFile);

    // Gorunen listedeki satirin bagimsiz bir kopyasini (QVariantMap) dondurur.
    // QML delegate'inin canli "model" nesnesi yerine bunu saklamak gerekir.
    Q_INVOKABLE QVariantMap packetAt(int pRow) const;

    QVariantMap lastValues() const { return mLastValues; }

signals:
    void captureFailed(const QString& pMessage);
    void countsChanged();
    void activeFilterChanged();
    void lastValuesChanged();

public slots:
    void onPacketCaptured(const CapturedPacket& pPacket);

private:
    bool matchRule(const CapturedPacket& pPacket, const CaptureRule& pRule) const;
    const CaptureRule* findMatchingRule(const CapturedPacket& pPacket) const;
    QList<ParsedField> parsePayload(const QByteArray& pPayload, const CaptureRule& pRule) const;
    DisplayPacket buildDisplayPacket(const CapturedPacket& pPacket, const CaptureRule& pRule) const;
    bool shouldDisplay(const DisplayPacket& pPacket) const;
    bool matchesFilter(const DisplayPacket& pPacket, const DisplayFilter& pFilter) const;
    QString parseFilter(const QString& pQuery, DisplayFilter& pOut) const;
    void rebuildDisplayList();
    void appendPacket(DisplayPacket pPacket);
    static QVariantMap toVariantMap(const DisplayPacket& pPacket);
    static QJsonObject toJson(const DisplayPacket& pPacket);
    static bool fromJson(const QJsonObject& pObj, DisplayPacket& pOut);

    RuleManager* mRuleManager;
    PacketCaptureWorker* mWorker;
    int mPacketCounter;
    QList<DisplayPacket> mAllPackets;     // rawId'ye gore artan sirada
    QList<DisplayPacket> mDisplayPackets; // mAllPackets'in filtrelenmis alt kumesi, ayni sirada

    // Durum filtreleri (Settings)
    bool mShowMismatchesOnly = false;
    bool mShowOkOnly = false;
    bool mShowCorruptedOnly = false;
    bool mChecksumEnabled = true;

    // "Last" kolonu: kural adi -> son degerler, ve QML bildirim sikligini sinirlayan bayrak
    QVariantMap mLastValues;
    bool mLastValuesNotifyPending = false;

    // Filtre cubugu
    QString mFilterText;
    DisplayFilter mFilter;
};

#endif // CAPTURECONTROLLER_H


================================================================================
== src/capturecontroller.cpp  (1093 satir)
================================================================================

#include "capturecontroller.h"
#include "adapterstats.h"
#include <QDateTime>
#include <QDebug>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QTimer>
#include <algorithm>
#include <cstring>
#include <pcap.h>

namespace
{
constexpr int kFlowFileVersion = 1;
const char* kFlowFormatName = "PacketSnifferFlow";

// Tip adindan dogal bayt boyutu (bilinmeyen tip => 0)
int naturalTypeSize(const QString& pType)
{
    if (pType == "int8" || pType == "uint8" || pType == "bool") return 1;
    if (pType == "int16" || pType == "uint16") return 2;
    if (pType == "int32" || pType == "uint32" || pType == "float") return 4;
    if (pType == "double") return 8;
    return 0;
}

// pSize bayti secilen bayt sirasina gore isaretsiz tam sayiya cevirir (hizalama sorunu yok).
quint64 readUInt(const uint8_t* pData, int pSize, bool pLittleEndian)
{
    quint64 tValue = 0;
    for (int i = 0; i < pSize; ++i)
    {
        const int tIdx = pLittleEndian ? (pSize - 1 - i) : i;
        tValue = (tValue << 8) | pData[tIdx];
    }
    return tValue;
}

QVariantList bytesToVariantList(const QByteArray& pBytes)
{
    QVariantList tList;
    tList.reserve(pBytes.size());
    for (char tByte : pBytes)
    {
        tList.append(static_cast<quint8>(tByte));
    }
    return tList;
}

QVariantList fieldsToVariantList(const QList<ParsedField>& pFields)
{
    QVariantList tList;
    for (const ParsedField& tField : pFields)
    {
        QVariantMap tMap;
        tMap["name"] = tField.mName;
        tMap["type"] = tField.mType;
        tMap["value"] = tField.mValue;
        tMap["group"] = tField.mGroup;
        tList.append(tMap);
    }
    return tList;
}

// "*" ve "?" iceren basit joker ifadesini tam eslesen regex'e cevirir.
QRegularExpression globToRegex(const QString& pGlob)
{
    QString tRx = "^";
    for (const QChar tCh : pGlob)
    {
        if (tCh == '*') tRx += ".*";
        else if (tCh == '?') tRx += ".";
        else tRx += QRegularExpression::escape(QString(tCh));
    }
    tRx += "$";
    return QRegularExpression(tRx, QRegularExpression::CaseInsensitiveOption);
}

QString urlToPath(const QUrl& pUrl)
{
    return pUrl.isLocalFile() ? pUrl.toLocalFile() : pUrl.toString();
}

QVariantMap result(bool pOk, const QString& pMessage)
{
    QVariantMap tMap;
    tMap["ok"] = pOk;
    tMap["message"] = pMessage;
    return tMap;
}

bool lessByRawId(const DisplayPacket& pPacket, int pRawId)
{
    return pPacket.mRawId < pRawId;
}
}

CaptureController::CaptureController(RuleManager* pRuleManager, QObject* pParent)
    : QAbstractListModel(pParent), mRuleManager(pRuleManager), mPacketCounter(1)
{
    mWorker = new PacketCaptureWorker(this);
    connect(mWorker, &PacketCaptureWorker::packetCaptured, this, &CaptureController::onPacketCaptured, Qt::QueuedConnection);
    connect(mWorker, &PacketCaptureWorker::captureError, this, &CaptureController::captureFailed, Qt::QueuedConnection);
}

CaptureController::~CaptureController()
{
    mWorker->stopCapture();
    mWorker->wait();
}

// ============================================================ Model

int CaptureController::rowCount(const QModelIndex& parent) const
{
    if (parent.isValid())
    {
        return 0;
    }
    return mDisplayPackets.count();
}

QVariant CaptureController::data(const QModelIndex& index, int role) const
{
    if (!index.isValid() || index.row() >= mDisplayPackets.count())
    {
        return QVariant();
    }

    const DisplayPacket& tPkt = mDisplayPackets[index.row()];

    switch (role)
    {
    case IdxRole:            return tPkt.mIdx;
    case TimeRole:           return tPkt.mCaptured.mTimestamp;
    case ProtocolRole:       return tPkt.mCaptured.mProtocol;
    case SrcRole:            return tPkt.mSrc;
    case DestRole:           return tPkt.mDest;
    case LengthRole:         return tPkt.mLength;
    case ExpectedLengthRole: return tPkt.mExpectedLength;
    case IsMismatchRole:     return tPkt.mIsMismatch;
    case IsFixedLengthRole:  return tPkt.mIsFixedLength;
    case StateTextRole:      return tPkt.mStateText;
    case RawBytesRole:       return bytesToVariantList(tPkt.mCaptured.mPayloadData);
    case ParsedFieldsRole:   return fieldsToVariantList(tPkt.mParsedFields);
    case RawIdRole:          return tPkt.mRawId;
    case RuleNameRole:       return tPkt.mRuleName;
    case IsImportedRole:     return tPkt.mIsImported;
    case IsReprocessedRole:  return tPkt.mIsReprocessed;
    }
    return QVariant();
}

QHash<int, QByteArray> CaptureController::roleNames() const
{
    QHash<int, QByteArray> tRoles;
    tRoles[IdxRole] = "idx";
    tRoles[TimeRole] = "time";
    tRoles[ProtocolRole] = "protocol";
    tRoles[SrcRole] = "src";
    tRoles[DestRole] = "dest";
    tRoles[LengthRole] = "length";
    tRoles[ExpectedLengthRole] = "expectedLength";
    tRoles[IsMismatchRole] = "isMismatch";
    tRoles[IsFixedLengthRole] = "isFixedLength";
    tRoles[StateTextRole] = "stateText";
    tRoles[RawBytesRole] = "rawBytes";
    tRoles[ParsedFieldsRole] = "parsedFields";
    tRoles[RawIdRole] = "rawId";
    tRoles[RuleNameRole] = "ruleName";
    tRoles[IsImportedRole] = "isImported";
    tRoles[IsReprocessedRole] = "isReprocessed";
    return tRoles;
}

QVariantMap CaptureController::toVariantMap(const DisplayPacket& pPacket)
{
    QVariantMap tMap;
    tMap["idx"] = pPacket.mIdx;
    tMap["rawId"] = pPacket.mRawId;
    tMap["time"] = pPacket.mCaptured.mTimestamp;
    tMap["protocol"] = pPacket.mCaptured.mProtocol;
    tMap["src"] = pPacket.mSrc;
    tMap["dest"] = pPacket.mDest;
    tMap["length"] = pPacket.mLength;
    tMap["expectedLength"] = pPacket.mExpectedLength;
    tMap["isMismatch"] = pPacket.mIsMismatch;
    tMap["isFixedLength"] = pPacket.mIsFixedLength;
    tMap["isLittleEndian"] = pPacket.mIsLittleEndian;
    tMap["stateText"] = pPacket.mStateText;
    tMap["ruleName"] = pPacket.mRuleName;
    tMap["isImported"] = pPacket.mIsImported;
    tMap["isReprocessed"] = pPacket.mIsReprocessed;
    tMap["rawBytes"] = bytesToVariantList(pPacket.mCaptured.mPayloadData);
    tMap["parsedFields"] = fieldsToVariantList(pPacket.mParsedFields);
    return tMap;
}

QVariantMap CaptureController::packetAt(int pRow) const
{
    if (pRow < 0 || pRow >= mDisplayPackets.count())
    {
        return QVariantMap();
    }
    return toVariantMap(mDisplayPackets[pRow]);
}

// ============================================================ Adaptorler / capture

QVariantList CaptureController::getNetworkAdapters()
{
    QVariantList tAdapterList;
    pcap_if_t *tAllDevs, *tDev;
    char tErrBuf[PCAP_ERRBUF_SIZE];

    if (pcap_findalldevs(&tAllDevs, tErrBuf) != -1)
    {
        for (tDev = tAllDevs; tDev != nullptr; tDev = tDev->next)
        {
            QVariantMap tMap;
            tMap["id"] = QString(tDev->name);
            QString tDesc = tDev->description ? QString(tDev->description) : QString(tDev->name);
            tMap["displayName"] = tDesc;
            // Bant kullanimi haritasindaki anahtar (Windows'ta adaptor GUID'i)
            tMap["statKey"] = AdapterStatsMonitor::keyForDevice(QString(tDev->name));
            tAdapterList.append(tMap);
        }
        pcap_freealldevs(tAllDevs);
    }
    else
    {
        qWarning() << "Npcap Error:" << tErrBuf;
    }
    return tAdapterList;
}

void CaptureController::startCapture(const QString& pDeviceId)
{
    mWorker->stopCapture();
    mWorker->wait();
    mWorker->startCapture(pDeviceId);
}

void CaptureController::stopCapture()
{
    mWorker->stopCapture();
}

void CaptureController::clearPackets()
{
    beginResetModel();
    mAllPackets.clear();
    mDisplayPackets.clear();
    mPacketCounter = 1;
    endResetModel();
    emit countsChanged();

    // Clear'a basinca Last kolonlari da bosalsin
    mLastValues.clear();
    emit lastValuesChanged();
}

// ============================================================ Gorunum filtreleri

bool CaptureController::shouldDisplay(const DisplayPacket& pPacket) const
{
    // 1) Settings durum filtresi: hic secim yoksa hepsi, varsa secilenlerden birine uyan
    const bool tAnyStateFilter = mShowMismatchesOnly || mShowOkOnly || mShowCorruptedOnly;
    if (tAnyStateFilter)
    {
        const bool tStateOk = (mShowMismatchesOnly && pPacket.mStateText == "Mismatch")
                           || (mShowOkOnly && pPacket.mStateText == "OK")
                           || (mShowCorruptedOnly && pPacket.mStateText == "Corrupted");
        if (!tStateOk)
        {
            return false;
        }
    }

    // 2) Filtre cubugu
    if (mFilter.mColumn != DisplayFilter::None && !matchesFilter(pPacket, mFilter))
    {
        return false;
    }
    return true;
}

void CaptureController::rebuildDisplayList()
{
    beginResetModel();
    mDisplayPackets.clear();
    for (const DisplayPacket& tPkt : std::as_const(mAllPackets))
    {
        if (shouldDisplay(tPkt))
        {
            mDisplayPackets.append(tPkt);
        }
    }
    endResetModel();
    emit countsChanged();
}

void CaptureController::setShowMismatchesOnly(bool pShow)
{
    mShowMismatchesOnly = pShow;
    rebuildDisplayList();
}

void CaptureController::setShowOkOnly(bool pShow)
{
    mShowOkOnly = pShow;
    rebuildDisplayList();
}

void CaptureController::setShowCorruptedOnly(bool pShow)
{
    mShowCorruptedOnly = pShow;
    rebuildDisplayList();
}

void CaptureController::setChecksumEnabled(bool pEnabled)
{
    mChecksumEnabled = pEnabled;
    mWorker->setChecksumEnabled(pEnabled);
}

// ============================================================ Filtre cubugu

QString CaptureController::parseFilter(const QString& pQuery, DisplayFilter& pOut) const
{
    pOut = DisplayFilter();
    const QString tQuery = pQuery.trimmed();
    if (tQuery.isEmpty())
    {
        return QString(); // filtre yok
    }

    static const QHash<QString, DisplayFilter::Column> kColumns = {
        {"#", DisplayFilter::Index}, {"no", DisplayFilter::Index}, {"idx", DisplayFilter::Index},
        {"time", DisplayFilter::Time},
        {"src", DisplayFilter::Src}, {"source", DisplayFilter::Src},
        {"dest", DisplayFilter::Dest}, {"dst", DisplayFilter::Dest}, {"destination", DisplayFilter::Dest},
        {"proto", DisplayFilter::Proto}, {"protocol", DisplayFilter::Proto},
        {"length", DisplayFilter::Length}, {"len", DisplayFilter::Length},
        {"state", DisplayFilter::State}, {"status", DisplayFilter::State},
        {"rule", DisplayFilter::Rule}
    };

    // Bicim: <kolon> <operator> <deger>. Bosluklar istege bagli ("length>100" de olur).
    // Iki karakterli operatorler regex'te once yazilir ki ">=" , ">" + "=" diye bolunmesin.
    static const QRegularExpression kQueryRx("^([#A-Za-z]+)\\s*(==|!=|>=|<=|=|>|<)\\s*(.*)$");
    const QRegularExpressionMatch tMatch = kQueryRx.match(tQuery);
    if (!tMatch.hasMatch())
    {
        // Operator yok. Kolon adi dogruysa daha anlasilir bir hata ver.
        static const QRegularExpression kFirstWordRx("^([#A-Za-z]+)");
        const QString tFirst = kFirstWordRx.match(tQuery).captured(1).toLower();
        if (kColumns.contains(tFirst))
        {
            return QString("Missing operator. Use e.g. '%1 = value'  (operators: = != < > <= >=)").arg(tFirst);
        }
        return QString("Unknown query. Syntax: <column> <operator> <value>. Type 'help' to see examples.");
    }

    const QString tKey = tMatch.captured(1).toLower();
    QString tOp = tMatch.captured(2);
    QString tValue = tMatch.captured(3).trimmed();

    if (!kColumns.contains(tKey))
    {
        return QString("Unknown column '%1'. Type 'help' to see all queries.").arg(tKey);
    }
    pOut.mColumn = kColumns.value(tKey);

    if (tValue.isEmpty())
    {
        return QString("Missing value. Usage: %1 %2 <value>  (type 'help')").arg(tKey, tOp);
    }
    // Bosluk iceren degerler icin istege bagli tirnak: rule = "My Rule"
    if (tValue.size() >= 2 && tValue.startsWith('"') && tValue.endsWith('"'))
    {
        tValue = tValue.mid(1, tValue.size() - 2);
    }

    // "==" ile "=" ayni; "!=" ise "=" sonucunun tersi
    if (tOp == "==")
    {
        tOp = "=";
    }
    if (tOp == "!=")
    {
        pOut.mNegate = true;
        tOp = "=";
    }
    pOut.mOp = tOp;

    // Sayisal kolonlar
    if (pOut.mColumn == DisplayFilter::Index || pOut.mColumn == DisplayFilter::Length)
    {
        bool tOk = false;
        const qint64 tNumber = tValue.toLongLong(&tOk);
        if (!tOk)
        {
            return QString("'%1' expects a number (e.g. %1 > 100).").arg(tKey);
        }
        pOut.mNumber = tNumber;
        return QString();
    }

    // Metin kolonlari: = ve != esitlik (jokerli olabilir), < > <= >= alfabetik
    const bool tIsEquality = (tOp == "=");
    const bool tHasWildcard = tValue.contains('*') || tValue.contains('?');
    if (!tIsEquality && tHasWildcard)
    {
        return QString("Wildcards (* ?) only work with = and !=.");
    }

    const QString tLower = tValue.toLower();

    if (tIsEquality && pOut.mColumn == DisplayFilter::Proto && tLower != "tcp" && tLower != "udp")
    {
        return QString("Unknown protocol '%1'. Use tcp or udp.").arg(tValue);
    }
    if (tIsEquality && pOut.mColumn == DisplayFilter::State
        && tLower != "ok" && tLower != "mismatch" && tLower != "corrupted")
    {
        return QString("Unknown state '%1'. Use ok, mismatch or corrupted.").arg(tValue);
    }

    pOut.mText = tLower;
    if (tIsEquality && tHasWildcard)
    {
        pOut.mUsePattern = true;
        pOut.mPattern = globToRegex(tValue);
    }
    return QString();
}

bool CaptureController::matchesFilter(const DisplayPacket& pPacket, const DisplayFilter& pFilter) const
{
    auto tTextMatch = [&pFilter](const QString& pCandidate) {
        if (pFilter.mOp != "=")
        {
            // < > <= >= : alfabetik karsilastirma (buyuk/kucuk harf duyarsiz)
            const int tCmp = pCandidate.compare(pFilter.mText, Qt::CaseInsensitive);
            if (pFilter.mOp == ">")  return tCmp >  0;
            if (pFilter.mOp == "<")  return tCmp <  0;
            if (pFilter.mOp == ">=") return tCmp >= 0;
            return tCmp <= 0; // "<="
        }
        if (pFilter.mUsePattern)
        {
            return pFilter.mPattern.match(pCandidate).hasMatch();
        }
        return pCandidate.compare(pFilter.mText, Qt::CaseInsensitive) == 0;
    };
    auto tNumMatch = [&pFilter](qint64 pValue) {
        if (pFilter.mOp == ">")  return pValue >  pFilter.mNumber;
        if (pFilter.mOp == "<")  return pValue <  pFilter.mNumber;
        if (pFilter.mOp == ">=") return pValue >= pFilter.mNumber;
        if (pFilter.mOp == "<=") return pValue <= pFilter.mNumber;
        return pValue == pFilter.mNumber;
    };

    bool tResult = false;
    switch (pFilter.mColumn)
    {
    case DisplayFilter::None:
        return true;
    case DisplayFilter::Index:
        tResult = tNumMatch(pPacket.mIdx);
        break;
    case DisplayFilter::Length:
        tResult = tNumMatch(pPacket.mLength);
        break;
    case DisplayFilter::Proto:
        tResult = tTextMatch(pPacket.mCaptured.mProtocol);
        break;
    case DisplayFilter::State:
        tResult = tTextMatch(pPacket.mStateText);
        break;
    case DisplayFilter::Time:
        // "time = 12:30" (jokersiz): 12:30 ile baslayanlar. Diger durumlar normal metin karsilastirmasi.
        if (pFilter.mOp == "=" && !pFilter.mUsePattern)
        {
            tResult = pPacket.mCaptured.mTimestamp.startsWith(pFilter.mText);
        }
        else
        {
            tResult = tTextMatch(pPacket.mCaptured.mTimestamp);
        }
        break;
    case DisplayFilter::Rule:
        tResult = tTextMatch(pPacket.mRuleName);
        break;
    case DisplayFilter::Src:
    case DisplayFilter::Dest:
    {
        // Esitlikte deger "ip", "port" ya da "ip:port" olabilir.
        // < > ile siralamada tam "ip:port" metni karsilastirilir.
        const bool tIsSrc = (pFilter.mColumn == DisplayFilter::Src);
        const QString tIp = tIsSrc ? pPacket.mCaptured.mSrcIp : pPacket.mCaptured.mDestIp;
        const QString tPort = QString::number(tIsSrc ? pPacket.mCaptured.mSrcPort : pPacket.mCaptured.mDestPort);
        const QString tFull = tIsSrc ? pPacket.mSrc : pPacket.mDest;
        if (pFilter.mOp == "=")
        {
            tResult = tTextMatch(tFull) || tTextMatch(tIp) || tTextMatch(tPort);
        }
        else
        {
            tResult = tTextMatch(tFull);
        }
        break;
    }
    }
    return pFilter.mNegate ? !tResult : tResult;
}

QString CaptureController::validateDisplayFilter(const QString& pQuery) const
{
    DisplayFilter tTmp;
    return parseFilter(pQuery, tTmp);
}

QString CaptureController::applyDisplayFilter(const QString& pQuery)
{
    DisplayFilter tNew;
    const QString tError = parseFilter(pQuery, tNew);
    if (!tError.isEmpty())
    {
        return tError; // hatali sorguda eski filtre kalir
    }
    mFilter = tNew;
    mFilterText = pQuery.trimmed();
    emit activeFilterChanged();
    rebuildDisplayList();
    return QString();
}

QVariantList CaptureController::filterHelp() const
{
    // Bu liste filtre cubugundaki "help" panelinde gosterilir; parseFilter ile uyumlu tutulmali.
    static const QList<QPair<QString, QString>> kItems = {
        {"help",                    "Show this list"},
        {"proto = tcp",             "Only TCP packets (values: tcp, udp)"},
        {"proto != udp",            "Everything except UDP"},
        {"state = mismatch",        "Packets in a state: ok, mismatch, corrupted"},
        {"state != ok",             "Everything that is not OK"},
        {"rule = PRIME*",           "Packets matched by a rule name (wildcards allowed)"},
        {"rule < M",                "Rule names alphabetically before 'M'"},
        {"src = 192.168.1.10",      "Source IP (any port)"},
        {"src = 5000",              "Source port"},
        {"src = 192.168.1.10:5000", "Exact source IP:port"},
        {"dest = 10.0.0.*",         "Destination with wildcards (* = anything, ? = one char)"},
        {"length = 64",             "Payload length equal to 64 bytes"},
        {"length > 100",            "Number comparisons: = != > < >= <="},
        {"# >= 500",                "Packet number (also: no, idx)"},
        {"time = 12:30",            "Time starting with 12:30"},
        {"time > 12:30:15",         "Time after 12:30:15 (text compares alphabetically)"},
        {"(empty) / Esc",           "Clear the filter"}
    };
    QVariantList tList;
    for (const auto& tItem : kItems)
    {
        QVariantMap tMap;
        tMap["query"] = tItem.first;
        tMap["definition"] = tItem.second;
        tList.append(tMap);
    }
    return tList;
}

// ============================================================ Paket isleme

const CaptureRule* CaptureController::findMatchingRule(const CapturedPacket& pPacket) const
{
    for (const CaptureRule& tRule : mRuleManager->getActiveRules())
    {
        if (matchRule(pPacket, tRule))
        {
            return &tRule;
        }
    }
    return nullptr;
}

DisplayPacket CaptureController::buildDisplayPacket(const CapturedPacket& pPacket, const CaptureRule& pRule) const
{
    DisplayPacket tDisp;
    tDisp.mCaptured = pPacket;
    tDisp.mSrc = pPacket.mSrcIp + ":" + QString::number(pPacket.mSrcPort);
    tDisp.mDest = pPacket.mDestIp + ":" + QString::number(pPacket.mDestPort);
    tDisp.mLength = pPacket.mPayloadLength;
    tDisp.mExpectedLength = pRule.mExpectedSize;
    tDisp.mIsFixedLength = pRule.mIsFixedLength;
    tDisp.mIsLittleEndian = pRule.mIsLittleEndian;
    tDisp.mRuleName = pRule.mRuleName;

    bool tLengthMismatch = false;
    if (pRule.mIsFixedLength && pRule.mExpectedSize > 0)
    {
        tLengthMismatch = (tDisp.mLength != tDisp.mExpectedLength);
    }
    tDisp.mIsMismatch = tLengthMismatch;

    if (tLengthMismatch)
    {
        tDisp.mStateText = "Mismatch";
    }
    else if (pPacket.mIsChecksumChecked && !pPacket.mIsChecksumValid)
    {
        tDisp.mStateText = "Corrupted";
    }
    else
    {
        tDisp.mStateText = "OK";
    }

    if (pRule.mIsFixedLength && !tLengthMismatch)
    {
        tDisp.mParsedFields = parsePayload(pPacket.mPayloadData, pRule);
    }
    return tDisp;
}

void CaptureController::appendPacket(DisplayPacket pPacket)
{
    pPacket.mRawId = mPacketCounter;
    pPacket.mIdx = mPacketCounter++;

    // Bellek siniri: en eski paketi at (gorunuyorsa tablodan da cikar).
    if (mAllPackets.size() >= kMaxStoredPackets)
    {
        const int tEvictedRawId = mAllPackets.first().mRawId;
        mAllPackets.removeFirst();
        if (!mDisplayPackets.isEmpty() && mDisplayPackets.first().mRawId == tEvictedRawId)
        {
            beginRemoveRows(QModelIndex(), 0, 0);
            mDisplayPackets.removeFirst();
            endRemoveRows();
        }
    }

    mAllPackets.append(pPacket);

    if (shouldDisplay(pPacket))
    {
        beginInsertRows(QModelIndex(), mDisplayPackets.count(), mDisplayPackets.count());
        mDisplayPackets.append(pPacket);
        endInsertRows();
    }
    emit countsChanged();
}

void CaptureController::onPacketCaptured(const CapturedPacket& pPacket)
{
    const CaptureRule* tMatchedRule = findMatchingRule(pPacket);
    if (tMatchedRule == nullptr)
    {
        return;
    }
    DisplayPacket tDisp = buildDisplayPacket(pPacket, *tMatchedRule);

    // "Last" kolonu: bu kuralin son basarili parse edilmis paketinin degerlerini hatirla.
    // Sadece canli akis (import / reprocess burayi cagirmaz). Filtreden bagimsiz.
    if (!tDisp.mParsedFields.isEmpty())
    {
        QVariantList tValues;
        tValues.reserve(tDisp.mParsedFields.size());
        for (const ParsedField& tField : std::as_const(tDisp.mParsedFields))
        {
            tValues.append(tField.mValue);
        }
        mLastValues.insert(tDisp.mRuleName, tValues);

        // Her pakette degil, en fazla ~10 Hz'de QML'e haber ver
        if (!mLastValuesNotifyPending)
        {
            mLastValuesNotifyPending = true;
            QTimer::singleShot(100, this, [this]()
            {
                mLastValuesNotifyPending = false;
                emit lastValuesChanged();
            });
        }
    }

    appendPacket(std::move(tDisp));
}

QVariantMap CaptureController::reprocessPacket(int pRawId)
{
    auto tAllIt = std::lower_bound(mAllPackets.begin(), mAllPackets.end(), pRawId, lessByRawId);
    if (tAllIt == mAllPackets.end() || tAllIt->mRawId != pRawId)
    {
        return result(false, "Packet is no longer in memory (cleared or evicted).");
    }

    // Checksum sonucu yakalama aninda hesaplanmisti (baslik saklanmiyor).
    // Checksum kontrolu SIMDI kapaliysa sonuc dikkate alinmaz.
    CapturedPacket tInput = tAllIt->mCaptured;
    tInput.mIsChecksumChecked = tInput.mIsChecksumChecked && mChecksumEnabled;

    const CaptureRule* tRule = findMatchingRule(tInput);
    if (tRule == nullptr)
    {
        return result(false, "No active rule matches this packet. It was left unchanged.");
    }

    DisplayPacket tNew = buildDisplayPacket(tInput, *tRule);
    tNew.mCaptured = tAllIt->mCaptured;   // orijinal ham veri korunur
    tNew.mIdx = tAllIt->mIdx;
    tNew.mRawId = tAllIt->mRawId;
    tNew.mIsImported = tAllIt->mIsImported;
    tNew.mIsReprocessed = true;
    *tAllIt = tNew;

    // Gorunen listeyi guncelle: satir kalir / kalkar / eklenir
    auto tDispIt = std::lower_bound(mDisplayPackets.begin(), mDisplayPackets.end(), pRawId, lessByRawId);
    const int tRow = static_cast<int>(tDispIt - mDisplayPackets.begin());
    const bool tWasVisible = (tDispIt != mDisplayPackets.end() && tDispIt->mRawId == pRawId);
    const bool tNowVisible = shouldDisplay(tNew);

    if (tWasVisible && tNowVisible)
    {
        *tDispIt = tNew;
        emit dataChanged(index(tRow), index(tRow));
    }
    else if (tWasVisible && !tNowVisible)
    {
        beginRemoveRows(QModelIndex(), tRow, tRow);
        mDisplayPackets.removeAt(tRow);
        endRemoveRows();
    }
    else if (!tWasVisible && tNowVisible)
    {
        beginInsertRows(QModelIndex(), tRow, tRow);
        mDisplayPackets.insert(tRow, tNew);
        endInsertRows();
    }
    emit countsChanged();

    QVariantMap tRes = result(true, QString("Packet #%1 reprocessed with rule '%2': %3%4")
                                        .arg(tNew.mIdx).arg(tNew.mRuleName).arg(tNew.mStateText)
                                        .arg(tNowVisible ? "" : " (hidden by current filters)"));
    tRes["packet"] = toVariantMap(tNew);
    return tRes;
}

bool CaptureController::matchRule(const CapturedPacket& pPacket, const CaptureRule& pRule) const
{
    // Kural kartindaki UDP/TCP secimi. Protokol izinli degilse bu kural eslesmez,
    // paket siradaki kurallara denenir.
    if (pPacket.mProtocol == "UDP" && !pRule.mAllowUdp)
    {
        return false;
    }
    if (pPacket.mProtocol == "TCP" && !pRule.mAllowTcp)
    {
        return false;
    }
    if (pRule.mSrcIp != "*" && !pRule.mSrcIp.isEmpty() && pRule.mSrcIp != pPacket.mSrcIp)
    {
        return false;
    }
    if (pRule.mDestIp != "*" && !pRule.mDestIp.isEmpty() && pRule.mDestIp != pPacket.mDestIp)
    {
        return false;
    }
    if (pRule.mSrcPort != "*" && !pRule.mSrcPort.isEmpty() && pRule.mSrcPort != QString::number(pPacket.mSrcPort))
    {
        return false;
    }
    if (pRule.mDestPort != "*" && !pRule.mDestPort.isEmpty() && pRule.mDestPort != QString::number(pPacket.mDestPort))
    {
        return false;
    }
    return true;
}

QList<ParsedField> CaptureController::parsePayload(const QByteArray& pPayload, const CaptureRule& pRule) const
{
    QList<ParsedField> tParsedList;
    const uint8_t* tBase = reinterpret_cast<const uint8_t*>(pPayload.constData());
    const bool tLittle = pRule.mIsLittleEndian;
    int tOffset = 0;

    for (const FieldDescriptor& tField : pRule.mSchemeVariables)
    {
        if (tField.mTypeName == "reserved")
        {
            if (tField.mByteSize <= 0 || tOffset + tField.mByteSize > pPayload.size())
            {
                ParsedField tErr;
                tErr.mName = tField.mVarName.isEmpty() ? QStringLiteral("reserved") : tField.mVarName;
                tErr.mType = tField.mTypeName;
                tErr.mGroup = tField.mGroupName;
                tErr.mValue = "ERR: Out of bounds";
                tParsedList.append(tErr);
                break;
            }
            tOffset += tField.mByteSize;
            continue;
        }

        ParsedField tParsed;
        tParsed.mName = tField.mVarName;
        tParsed.mType = tField.mTypeName;
        tParsed.mGroup = tField.mGroupName;

        const int tSize = naturalTypeSize(tField.mTypeName);
        if (tSize == 0)
        {
            tParsed.mValue = "ERR: Unknown type";
            tParsedList.append(tParsed);
            break;
        }

        if (tOffset + tSize > pPayload.size())
        {
            tParsed.mValue = "ERR: Out of bounds";
            tParsedList.append(tParsed);
            break;
        }

        const quint64 tRaw = readUInt(tBase + tOffset, tSize, tLittle);
        const QString& tType = tField.mTypeName;

        if (tType == "bool")
        {
            tParsed.mValue = (tRaw != 0) ? QStringLiteral("true") : QStringLiteral("false");
        }
        else if (tType == "uint8" || tType == "uint16" || tType == "uint32")
        {
            tParsed.mValue = QString::number(tRaw);
        }
        else if (tType == "int8")
        {
            tParsed.mValue = QString::number(static_cast<qint8>(tRaw));
        }
        else if (tType == "int16")
        {
            tParsed.mValue = QString::number(static_cast<qint16>(tRaw));
        }
        else if (tType == "int32")
        {
            tParsed.mValue = QString::number(static_cast<qint32>(tRaw));
        }
        else if (tType == "float")
        {
            const quint32 tBits = static_cast<quint32>(tRaw);
            float tFloat;
            std::memcpy(&tFloat, &tBits, sizeof(tFloat));
            tParsed.mValue = QString::number(tFloat, 'f', 3);
        }
        else // double
        {
            double tDouble;
            std::memcpy(&tDouble, &tRaw, sizeof(tDouble));
            tParsed.mValue = QString::number(tDouble, 'f', 6);
        }

        tParsedList.append(tParsed);
        tOffset += tSize;
    }
    return tParsedList;
}

// ============================================================ Flow JSON

QJsonObject CaptureController::toJson(const DisplayPacket& pPacket)
{
    const CapturedPacket& tCap = pPacket.mCaptured;
    QJsonObject tObj;
    tObj["idx"] = pPacket.mIdx;
    tObj["time"] = tCap.mTimestamp;
    tObj["protocol"] = tCap.mProtocol;
    tObj["srcIp"] = tCap.mSrcIp;
    tObj["srcPort"] = tCap.mSrcPort;
    tObj["destIp"] = tCap.mDestIp;
    tObj["destPort"] = tCap.mDestPort;
    tObj["payloadLength"] = tCap.mPayloadData.size();
    tObj["payloadHex"] = QString::fromLatin1(tCap.mPayloadData.toHex());
    tObj["checksumChecked"] = tCap.mIsChecksumChecked;
    tObj["checksumValid"] = tCap.mIsChecksumValid;

    // Paketin islendigi andaki kural bilgisi ve sonuc
    QJsonObject tRule;
    tRule["name"] = pPacket.mRuleName;
    tRule["isFixedLength"] = pPacket.mIsFixedLength;
    tRule["isLittleEndian"] = pPacket.mIsLittleEndian;
    tRule["expectedSize"] = pPacket.mExpectedLength;
    tObj["rule"] = tRule;

    tObj["state"] = pPacket.mStateText;
    tObj["isMismatch"] = pPacket.mIsMismatch;
    tObj["isReprocessed"] = pPacket.mIsReprocessed;

    QJsonArray tFields;
    for (const ParsedField& tField : pPacket.mParsedFields)
    {
        QJsonObject tF;
        tF["name"] = tField.mName;
        tF["type"] = tField.mType;
        tF["value"] = tField.mValue;
        if (!tField.mGroup.isEmpty())
        {
            tF["group"] = tField.mGroup;
        }
        tFields.append(tF);
    }
    tObj["parsedFields"] = tFields;
    return tObj;
}

bool CaptureController::fromJson(const QJsonObject& pObj, DisplayPacket& pOut)
{
    static const QRegularExpression kHexRx("^([0-9a-fA-F]{2})*$");

    const QString tProto = pObj["protocol"].toString().toUpper();
    const QString tSrcIp = pObj["srcIp"].toString();
    const QString tDestIp = pObj["destIp"].toString();
    const int tSrcPort = pObj["srcPort"].toInt(-1);
    const int tDestPort = pObj["destPort"].toInt(-1);
    const QString tHex = pObj["payloadHex"].toString();

    if ((tProto != "UDP" && tProto != "TCP") || tSrcIp.isEmpty() || tDestIp.isEmpty()
        || tSrcPort < 0 || tSrcPort > 65535 || tDestPort < 0 || tDestPort > 65535
        || !pObj.contains("payloadHex") || !kHexRx.match(tHex).hasMatch())
    {
        return false;
    }

    CapturedPacket tCap;
    tCap.mProtocol = tProto;
    tCap.mSrcIp = tSrcIp;
    tCap.mDestIp = tDestIp;
    tCap.mSrcPort = static_cast<quint16>(tSrcPort);
    tCap.mDestPort = static_cast<quint16>(tDestPort);
    tCap.mPayloadData = QByteArray::fromHex(tHex.toLatin1());
    tCap.mPayloadLength = tCap.mPayloadData.size();
    tCap.mTimestamp = pObj["time"].toString();
    tCap.mIsChecksumChecked = pObj["checksumChecked"].toBool(false);
    tCap.mIsChecksumValid = pObj["checksumValid"].toBool(true);

    DisplayPacket tDisp;
    tDisp.mCaptured = tCap;
    tDisp.mSrc = tSrcIp + ":" + QString::number(tSrcPort);
    tDisp.mDest = tDestIp + ":" + QString::number(tDestPort);
    tDisp.mLength = tCap.mPayloadLength;

    const QJsonObject tRule = pObj["rule"].toObject();
    tDisp.mRuleName = tRule["name"].toString();
    tDisp.mIsFixedLength = tRule["isFixedLength"].toBool(false);
    tDisp.mIsLittleEndian = tRule["isLittleEndian"].toBool(true);
    tDisp.mExpectedLength = tRule["expectedSize"].toInt(0);

    const QString tState = pObj["state"].toString();
    tDisp.mStateText = (tState == "OK" || tState == "Mismatch" || tState == "Corrupted") ? tState : "OK";
    tDisp.mIsMismatch = pObj["isMismatch"].toBool(tDisp.mStateText == "Mismatch");
    tDisp.mIsReprocessed = pObj["isReprocessed"].toBool(false);
    tDisp.mIsImported = true;

    const QJsonArray tFields = pObj["parsedFields"].toArray();
    for (const QJsonValue& tVal : tFields)
    {
        const QJsonObject tF = tVal.toObject();
        ParsedField tField;
        tField.mName = tF["name"].toString();
        tField.mType = tF["type"].toString();
        tField.mValue = tF["value"].toString();
        tField.mGroup = tF["group"].toString();
        tDisp.mParsedFields.append(tField);
    }

    pOut = tDisp;
    return true;
}

QVariantMap CaptureController::exportFlow(const QUrl& pFile, bool pOnlyVisible)
{
    const QList<DisplayPacket>& tSource = pOnlyVisible ? mDisplayPackets : mAllPackets;
    if (tSource.isEmpty())
    {
        return result(false, "There are no packets to save.");
    }

    QJsonArray tPackets;
    for (const DisplayPacket& tPkt : tSource)
    {
        tPackets.append(toJson(tPkt));
    }

    QJsonObject tRoot;
    tRoot["format"] = kFlowFormatName;
    tRoot["version"] = kFlowFileVersion;
    tRoot["exportedAt"] = QDateTime::currentDateTime().toString(Qt::ISODate);
    tRoot["packetCount"] = tPackets.size();
    tRoot["packets"] = tPackets;

    const QString tPath = urlToPath(pFile);
    QSaveFile tFile(tPath);
    if (!tFile.open(QIODevice::WriteOnly))
    {
        return result(false, QString("Could not open file: %1").arg(tFile.errorString()));
    }
    tFile.write(QJsonDocument(tRoot).toJson(QJsonDocument::Indented));
    if (!tFile.commit())
    {
        return result(false, QString("Could not save file: %1").arg(tFile.errorString()));
    }

    QVariantMap tRes = result(true, QString("Saved %1 packets to %2").arg(tPackets.size()).arg(tPath));
    tRes["count"] = tPackets.size();
    return tRes;
}

QVariantMap CaptureController::importFlow(const QUrl& pFile)
{
    const QString tPath = urlToPath(pFile);
    QFile tFile(tPath);
    if (!tFile.open(QIODevice::ReadOnly))
    {
        return result(false, QString("Could not open file: %1").arg(tFile.errorString()));
    }

    QJsonParseError tErr;
    const QJsonDocument tDoc = QJsonDocument::fromJson(tFile.readAll(), &tErr);
    if (tErr.error != QJsonParseError::NoError)
    {
        return result(false, QString("Invalid JSON: %1").arg(tErr.errorString()));
    }
    const QJsonObject tRoot = tDoc.object();
    if (tRoot["format"].toString() != kFlowFormatName)
    {
        return result(false, "This is not a Packet Sniffer flow file.");
    }
    if (tRoot["version"].toInt() > kFlowFileVersion)
    {
        return result(false, "This flow file was made by a newer version of the app.");
    }

    // Once hepsini ayristir, sonra tek seferde ekle (tabloyu bir kez yenile)
    QList<DisplayPacket> tImported;
    int tSkipped = 0;
    for (const QJsonValue& tVal : tRoot["packets"].toArray())
    {
        DisplayPacket tPkt;
        if (fromJson(tVal.toObject(), tPkt))
        {
            tImported.append(tPkt);
        }
        else
        {
            ++tSkipped;
        }
    }

    if (tImported.isEmpty())
    {
        QVariantMap tRes = result(false, QString("No valid packets found (%1 skipped).").arg(tSkipped));
        tRes["count"] = 0;
        tRes["skipped"] = tSkipped;
        return tRes;
    }

    for (DisplayPacket& tPkt : tImported)
    {
        tPkt.mRawId = mPacketCounter;
        tPkt.mIdx = mPacketCounter++;
        mAllPackets.append(tPkt);
    }
    // Bellek siniri
    const int tOverflow = mAllPackets.size() - kMaxStoredPackets;
    if (tOverflow > 0)
    {
        mAllPackets.erase(mAllPackets.begin(), mAllPackets.begin() + tOverflow);
    }
    rebuildDisplayList();

    QString tMsg = QString("Imported %1 packets").arg(tImported.size());
    if (tSkipped > 0)
    {
        tMsg += QString(" (%1 invalid entries skipped)").arg(tSkipped);
    }
    QVariantMap tRes = result(true, tMsg);
    tRes["count"] = tImported.size();
    tRes["skipped"] = tSkipped;
    return tRes;
}


================================================================================
== qml/Main.qml  (672 satir)
================================================================================

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import QtCore
import "components"

ApplicationWindow
{
    id: root
    width: 1440
    height: 860
    minimumWidth: 1024
    minimumHeight: 600
    visible: true
    title: qsTr("Packet Sniffer - EPST Packet Inspector Tool")
    color: "#11111b"

    property bool isCapturing: false
    property bool developerMode: startInDeveloperMode

    // ---- Kaydedilen ayarlar (Windows: HKEY_CURRENT_USER\Software\EPST\PacketSniffer)
    // Her degisiklik aninda yazilir, sonraki acilista ayni haliyle gelir.
    Settings
    {
        id: appSettingsStore
        category: "app"

        property string adapterId: ""
        property bool showMismatchesOnly: false
        property bool showOkOnly: false
        property bool showCorruptedOnly: false
        property bool checksumEnabled: true
        property bool exportOnlyVisible: false

        property var trackedRules: []
        property string trackerLayout: "side"      // "side" ya da "stacked"
        property bool autoScroll: true

        property bool colShowIndex: true
        property bool colShowTime: true
        property bool colShowSrc: true
        property bool colShowDest: true
        property bool colShowRule: true
        property bool colShowProtocol: true
        property bool colShowLength: true
        property bool colShowState: true

        property string injectionHost: "127.0.0.1"
        property int injectionPort: 49000
        property bool injectionAutoConnect: true

        property string pinHash: ""                 // bos = varsayilan PIN
    }

    // Panel duzeni her mod icin ayri saklanir
    Settings
    {
        id: userLayout
        category: "layout_user"
        property bool showRuleManager: true
        property bool showTracker: true
        property bool showFlow: false
        property bool showInspector: false
        property var hSplit
        property var vSplit
    }
    Settings
    {
        id: devLayout
        category: "layout_dev"
        property bool showRuleManager: true
        property bool showTracker: true
        property bool showFlow: true
        property bool showInspector: true
        property var hSplit
        property var vSplit
    }

    // Menu cubugu (AppMenuBar) ayarlara "app.appSettings" uzerinden erisir
    readonly property var appSettings: appSettingsStore
    readonly property var layoutSettings: developerMode ? devLayout : userLayout

    readonly property bool showRuleManager: layoutSettings.showRuleManager
    readonly property bool showTracker: layoutSettings.showTracker
    readonly property bool showFlow: layoutSettings.showFlow
    readonly property bool showInspector: layoutSettings.showInspector
    readonly property bool showRightPanel: showFlow || showInspector

    readonly property var trackedRules: appSettings.trackedRules

    function setPanelVisible(pKey, pVisible)
    {
        root.layoutSettings[pKey] = pVisible;
    }

    function saveSplitState()
    {
        root.layoutSettings.hSplit = horizontalSplitter.saveState();
        root.layoutSettings.vSplit = verticalSplitter.saveState();
    }
    // Kayitli boyut yoksa o modun varsayilan boyutlari
    function applyDefaultSizes()
    {
        ruleManagerPanel.SplitView.preferredWidth = root.developerMode ? 420 : 260;
        trackerPanel.SplitView.preferredWidth = 320;
        trafficTable.SplitView.preferredHeight = 440;
    }
    function restoreSplitState()
    {
        root.applyDefaultSizes();
        if (root.layoutSettings.hSplit)
        {
            horizontalSplitter.restoreState(root.layoutSettings.hSplit);
        }
        if (root.layoutSettings.vSplit)
        {
            verticalSplitter.restoreState(root.layoutSettings.vSplit);
        }
    }

    // Window > Reset Layout: o modun varsayilan panelleri ve boyutlari
    function resetLayout()
    {
        root.layoutSettings.showRuleManager = true;
        root.layoutSettings.showTracker = true;
        root.layoutSettings.showFlow = root.developerMode;
        root.layoutSettings.showInspector = root.developerMode;
        root.layoutSettings.hSplit = undefined;
        root.layoutSettings.vSplit = undefined;
        Qt.callLater(root.restoreSplitState);
        root.notify(qsTr("Layout reset."), false);
    }

    function toggleTracked(pRuleName)
    {
        let tList = root.trackedRules.slice();
        let tPos = tList.indexOf(pRuleName);
        if (tPos >= 0)
        {
            tList.splice(tPos, 1);
        }
        else
        {
            tList.push(pRuleName);
            root.setPanelVisible("showTracker", true);
        }
        appSettings.trackedRules = tList;
    }
    function toggleDeveloperMode()
    {
        root.saveSplitState();
        if(root.developerMode)
        {
            root.contentItem.forceActiveFocus();
            ruleManagerPanel.saveRulesNow();
        }
        root.developerMode = !root.developerMode;
        // Yeni modun panelleri gorunur olduktan sonra o modun boyutlarini yukle
        Qt.callLater(root.restoreSplitState);
        root.notify(root.developerMode ? qsTr("Developer mode enabled"): qsTr("User mode enabled"), false);
    }

    // ---- Settings basligina 7 tiklama
    property int settingsClickCount: 0
    Timer
    {
        id: settingsClickTimer
        interval: 2000
        onTriggered: root.settingsClickCount = 0
    }
    // 7. tiklamada true doner (menu kapandiktan sonra developerGesture cagrilir)
    function registerSettingsClick()
    {
        settingsClickTimer.restart();
        root.settingsClickCount++;
        if (root.settingsClickCount >= 7)
        {
            root.settingsClickCount = 0;
            settingsClickTimer.stop();
            return true;
        }
        return false;
    }
    // Developer'a gecis PIN ister, kullaniciya donus dogrudan
    function developerGesture()
    {
        if (root.developerMode)
        {
            root.toggleDeveloperMode();
        }
        else
        {
            root.openPinDialog("enter");
        }
    }

    // ---- Ag adaptorleri (Settings > Network Interface)
    property var adapters: captureController.getNetworkAdapters()
    readonly property var currentAdapter: findAdapter(appSettings.adapterId)
    readonly property string currentAdapterId: currentAdapter ? currentAdapter.id : ""
    readonly property string currentAdapterName: currentAdapter ? currentAdapter.displayName : qsTr("No adapter")
    readonly property string currentStatKey: currentAdapter ? currentAdapter.statKey : ""

    function findAdapter(pId)
    {
        for (let i = 0; i < root.adapters.length; ++i)
        {
            if (root.adapters[i].id === pId)
            {
                return root.adapters[i];
            }
        }
        return null;
    }
    // Kayitli adaptor yoksa loopback, o da yoksa ilk adaptor
    function pickDefaultAdapter()
    {
        if (findAdapter(appSettings.adapterId) || root.adapters.length === 0)
        {
            return;
        }
        for (let i = 0; i < root.adapters.length; ++i)
        {
            let tA = root.adapters[i];
            if (tA.id.toLowerCase().indexOf("loopback") >= 0 || tA.displayName.toLowerCase().indexOf("loopback") >= 0)
            {
                appSettings.adapterId = tA.id;
                return;
            }
        }
        appSettings.adapterId = root.adapters[0].id;
    }
    function selectAdapter(pId)
    {
        appSettings.adapterId = pId;
        if (root.isCapturing)
        {
            captureController.startCapture(pId);
        }
    }
    function refreshAdapters()
    {
        root.adapters = captureController.getNetworkAdapters();
        root.pickDefaultAdapter();
    }
    // Adaptorun bant kullanim metni (adapterStats her saniye gunceller)
    function rateText(pStatKey)
    {
        let tEntry = pStatKey ? adapterStats.rates[pStatKey] : undefined;
        return tEntry ? tEntry.text : "—";
    }
    function isBusy(pStatKey)
    {
        let tEntry = pStatKey ? adapterStats.rates[pStatKey] : undefined;
        return tEntry ? (tEntry.rxBps + tEntry.txBps) > 1024 : false;
    }

    // ---- Yakalama ve flow islemleri (menu ve kisayollar cagirir)
    function startStopCapture()
    {
        if (!root.isCapturing)
        {
            let errMsg = ruleManagerPanel.validateRules();
            if (errMsg !== "")
            {
                root.notify(errMsg, true);
                return;
            }
            if (root.currentAdapterId === "")
            {
                root.notify(qsTr("No network interface selected (Settings > Network Interface)."), true);
                return;
            }
            ruleManager.syncRulesFromJson(ruleManagerPanel.exportRulesToJson());
            captureController.startCapture(root.currentAdapterId);
            root.isCapturing = true;
        } else
        {
            captureController.stopCapture();
            root.isCapturing = false;
        }
    }
    function clearFlow()
    {
        captureController.clearPackets();
        inspectorPanel.packetData = null;
        trafficTable.selectedPacket = null;
    }
    function openSaveFlow()
    {
        if (captureController.totalCount === 0)
        {
            root.notify(qsTr("There are no packets to save."), true);
            return;
        }
        saveFlowDialog.onlyVisible = appSettings.exportOnlyVisible;
        saveFlowDialog.open();
    }
    function openImportFlow()
    {
        importFlowDialog.open();
    }
    function openRulesFileDialog()
    {
        rulesFileDialog.open();
    }
    function openInjectionDialog()
    {
        injectionDialog.open();
    }
    function openPinDialog(pMode)
    {
        pinDialog.openFor(pMode);
    }
    // pTopic: HelpDialog'daki konu anahtari ("start", "vars", "details"...)
    function openHelp(pTopic)
    {
        helpDialog.openTopic(pTopic);
    }
    // Help menusu konulari buradan okur (moda gore filtrelenmis)
    readonly property var helpTopics: helpDialog.shownTopics

    // Ayar degisince ilgili C++ tarafina uygula
    Connections
    {
        target: appSettings
        function onShowMismatchesOnlyChanged() { captureController.setShowMismatchesOnly(appSettings.showMismatchesOnly) }
        function onShowOkOnlyChanged() { captureController.setShowOkOnly(appSettings.showOkOnly) }
        function onShowCorruptedOnlyChanged() { captureController.setShowCorruptedOnly(appSettings.showCorruptedOnly) }
        function onChecksumEnabledChanged() { captureController.setChecksumEnabled(appSettings.checksumEnabled) }
    }
    // Injection ayarlari degisince kaydet
    Connections
    {
        target: injection
        function onHostChanged() { appSettings.injectionHost = injection.host }
        function onPortChanged() { appSettings.injectionPort = injection.port }
        function onAutoConnectChanged() { appSettings.injectionAutoConnect = injection.autoConnect }
    }

    Component.onCompleted:
    {
        // Kayitli ayarlari uygula
        captureController.setShowMismatchesOnly(appSettings.showMismatchesOnly);
        captureController.setShowOkOnly(appSettings.showOkOnly);
        captureController.setShowCorruptedOnly(appSettings.showCorruptedOnly);
        captureController.setChecksumEnabled(appSettings.checksumEnabled);
        root.pickDefaultAdapter();

        // Injection: iki modda da calisir, acilista hemen baglanmayi dener (sonra 3 sn'de bir)
        injection.host = appSettings.injectionHost;
        injection.port = appSettings.injectionPort;
        injection.autoConnect = appSettings.injectionAutoConnect;

        // Panel boyutlari: kayitli olani yukle (yoksa varsayilan)
        Qt.callLater(root.restoreSplitState);
    }

    onClosing:
    {
        root.saveSplitState();
        root.contentItem.forceActiveFocus();
        ruleManagerPanel.saveRulesNow();
    }

    Connections
    {
        target: captureController
        function onCaptureFailed(message)
        {
            root.isCapturing = false
            root.notify(message, true)
        }
    }

    function notify(pMessage, pIsError)
    {
        validationPopup.message = pMessage;
        validationPopup.isError = pIsError;
        validationPopup.open();
        pTimer.restart();
    }

    function reprocessSelected(pRawId)
    {
        let tErr = ruleManagerPanel.validateRules();
        if (tErr !== "")
        {
            root.notify(tErr, true);
            return;
        }
        ruleManager.syncRulesFromJson(ruleManagerPanel.exportRulesToJson());
        let tRes = captureController.reprocessPacket(pRawId);
        if (tRes.ok)
        {
            inspectorPanel.packetData = tRes.packet;
            trafficTable.selectedPacket = tRes.packet;
        }
        root.notify(tRes.message, !tRes.ok);
    }

    // ---- Klavye kisayollari
    Shortcut
    {
        sequence: "F5"
        onActivated: root.startStopCapture()
    }
    Shortcut
    {
        sequence: "Ctrl+L"
        onActivated: root.clearFlow()
    }
    Shortcut
    {
        sequence: "Ctrl+S"
        onActivated: root.openSaveFlow()
    }
    Shortcut
    {
        sequence: "Ctrl+O"
        onActivated: root.openImportFlow()
    }
    Shortcut
    {
        sequence: "F1"
        onActivated: root.openHelp("start")
    }

    FileDialog
    {
        id: saveFlowDialog
        property bool onlyVisible: false
        title: qsTr("Save Flow as JSON")
        fileMode: FileDialog.SaveFile
        nameFilters: [qsTr("JSON files (*.json)"), qsTr("All files (*)")]
        defaultSuffix: "json"
        onAccepted:
        {
            let tRes = captureController.exportFlow(selectedFile, onlyVisible);
            root.notify(tRes.message, !tRes.ok);
        }
    }

    FileDialog
    {
        id: importFlowDialog
        title: qsTr("Import Flow from JSON")
        fileMode: FileDialog.OpenFile
        nameFilters: [qsTr("JSON files (*.json)"), qsTr("All files (*)")]
        onAccepted:
        {
            let tRes = captureController.importFlow(selectedFile);
            root.notify(tRes.message, !tRes.ok);
        }
    }

    // ---- Pencereler
    InjectionDialog
    {
        id: injectionDialog
    }
    PinDialog
    {
        id: pinDialog
        pinHash: appSettings.pinHash
        onPinAccepted: root.toggleDeveloperMode()
        onPinHashChangeRequested: newHash =>
        {
            appSettings.pinHash = newHash;
            root.notify(qsTr("Developer PIN changed."), false);
        }
    }
    RulesFileDialog
    {
        id: rulesFileDialog
        rulesSource: ruleManagerPanel
        onRulesFileChanged: ruleManagerPanel.reloadRules()
        onNotifyRequested: (message, isError) => root.notify(message, isError)
    }
    HelpDialog
    {
        id: helpDialog
        developerMode: root.developerMode
    }

    Popup
    {
        id: validationPopup
        x: Math.round((parent.width - width) / 2)
        y: 40
        width: 520
        height: Math.max(60, toastText.implicitHeight + 24)
        modal: false
        focus: false
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Rectangle
        {
            color: validationPopup.isError ? "#3e2029" : "#1c3327"
            border.color: validationPopup.isError ? "#f38ba8" : "#a6e3a1"
            radius: 8
        }
        property string message: ""
        property bool isError: true
        contentItem: RowLayout
        {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10
            Label
            {
                text: validationPopup.isError ? "⚠️" : "✔"
                color: "#a6e3a1"
                font.pixelSize: 18
            }
            Label
            {
                id: toastText
                text: validationPopup.message
                color: "#cdd6f4"
                font.pixelSize: 12
                font.bold: true
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }
        Timer
        {
            id: pTimer; interval: 4000; onTriggered: validationPopup.close()
        }
        onOpened: pTimer.restart()
    }

    // Ust menu cubugu (File / Settings / Window / Help + yakalama kontrolleri)
    menuBar: AppMenuBar
    {
        app: root
    }

    ColumnLayout
    {
        id: mainContent
        anchors.fill: parent
        spacing: 0

        // Split wiews:
        SplitView
        {
            id: horizontalSplitter
            Layout.fillWidth: true
            Layout.fillHeight: true
            orientation: Qt.Horizontal

            handle: Rectangle
            {
                implicitWidth: 5
                color: SplitHandle.hovered || SplitHandle.pressed ? "#89b4fa" : "#242432"
                Behavior on color
                {
                    ColorAnimation
                    {
                        duration: 120
                    }
                }
            }

            RuleManagerPanel
            {
                id: ruleManagerPanel
                developerMode: root.developerMode
                visible: root.showRuleManager
                trackedRules: root.trackedRules
                onViewVariablesRequested: (ruleName, varNames) => root.toggleTracked(ruleName)
                onCloseRequested: root.setPanelVisible("showRuleManager", false)
                onNotifyRequested: (message, isError) => root.notify(message, isError)
                // Kullanici modunda kartlar kucuk oldugu icin panel daha da daraltilabilir
                // (genislik: applyDefaultSizes / kayitli boyut)
                SplitView.preferredWidth: 420
                SplitView.minimumWidth: root.developerMode ? 340 : 180
                SplitView.fillWidth: !root.showTracker && !root.showRightPanel
                SplitView.maximumWidth: (!root.showTracker && !root.showRightPanel) ? 100000 : 650
                Layout.fillHeight: true
                onRulesModified:
                {
                    if (root.isCapturing)
                    {
                        if (ruleManagerPanel.validateRules() === "")
                        {
                            ruleManager.syncRulesFromJson(ruleManagerPanel.exportRulesToJson());
                        }
                    }
                }
            }

            // yatay split view
            VariableTrackerPanel
            {
                id: trackerPanel
                visible: root.showTracker
                trackedRules: root.trackedRules
                ruleSource: ruleManagerPanel
                layoutMode: appSettings.trackerLayout
                onCloseRequested: root.setPanelVisible("showTracker", false)
                onUntrackRequested: ruleName => root.toggleTracked(ruleName)
                onNotifyRequested: (message, isError) => root.notify(message, isError)
                SplitView.preferredWidth: 320
                SplitView.minimumWidth: 220
                SplitView.fillWidth: !root.showRightPanel
            }

            // Vert split view
            SplitView
            {
                id: verticalSplitter
                visible: root.showRightPanel
                SplitView.fillWidth: true
                Layout.fillHeight: true
                orientation: Qt.Vertical

                handle: Rectangle
                {
                    implicitHeight: 5
                    color: SplitHandle.hovered || SplitHandle.pressed ? "#89b4fa" : "#242432"
                    Behavior on color
                    {
                        ColorAnimation
                        {
                            duration: 120
                        }
                    }
                }

                TrafficFlowTable
                {
                    id: trafficTable
                    visible: root.showFlow
                    onCloseRequested: root.setPanelVisible("showFlow", false)
                    autoScroll: appSettings.autoScroll
                    colShowIndex: appSettings.colShowIndex
                    colShowTime: appSettings.colShowTime
                    colShowSrc: appSettings.colShowSrc
                    colShowDest: appSettings.colShowDest
                    colShowRule: appSettings.colShowRule
                    colShowProtocol: appSettings.colShowProtocol
                    colShowLength: appSettings.colShowLength
                    colShowState: appSettings.colShowState
                    SplitView.fillHeight: !root.showInspector
                    SplitView.preferredHeight: 440
                    SplitView.minimumHeight: 200
                    SplitView.fillWidth: true

                    onPacketSelected: function(packet)
                    {
                        inspectorPanel.packetData = packet
                    }
                }

                PacketInspectorPanel
                {
                    id: inspectorPanel
                    visible: root.showInspector
                    onCloseRequested: root.setPanelVisible("showInspector", false)
                    developerMode: root.developerMode
                    SplitView.fillHeight: true
                    SplitView.minimumHeight: 220
                    SplitView.fillWidth: true
                    onReprocessRequested: rawId => root.reprocessSelected(rawId)
                }
            }
        }
    }
}


================================================================================
== qml/components/RuleManagerPanel.qml  (1963 satir)
================================================================================

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle
{
    id: root
    color: "#181825"
    border.color: "#313244"
    border.width: 1

    property bool developerMode: false
    property int activeRuleCount: 0

    property var trackedRules: []

    property int schemeRevision: 0

    signal rulesModified()
    signal viewVariablesRequested(string ruleName, var varNames)
    signal closeRequested()
    signal notifyRequested(string message, bool isError)

    function ruleIndexByName(pRuleName)
    {
        for (let i = 0; i < rulesModel.count; ++i)
        {
            if (rulesModel.get(i).ruleName === pRuleName)
            {
                return i;
            }
        }
        return -1;
    }

    function variableNamesByRule(pRuleName)
    {
        let tIndex = ruleIndexByName(pRuleName);
        return (tIndex >= 0) ? variableNames(tIndex) : [];
    }

    function trackerRowsByRule(pRuleName)
    {
        let tIndex = ruleIndexByName(pRuleName);
        if (tIndex < 0)
        {
            return [];
        }
        let tList = rulesModel.get(tIndex).schemeVariables;
        let tRows = [];
        let tValueIndex = 0;
        for (let j = 0; j < tList.count; ++j)
        {
            let tRow = tList.get(j);
            if (tRow.rowKind === "struct")
            {
                tRows.push({ kind: "header", name: tRow.varName, groupId: tRow.groupId });
            }
            else if (tRow.typeName !== "reserved")
            {
                tRows.push({ kind: "var", name: tRow.varName, type: tRow.typeName,
                             valueIndex: tValueIndex, groupId: tRow.groupId });
                tValueIndex++;
            }
        }
        return tRows.filter((pRow, k) => pRow.kind !== "header"
                            || (k + 1 < tRows.length && tRows[k + 1].kind === "var" && tRows[k + 1].groupId === pRow.groupId));
    }

    // Kural adina gore dataref oneki (Variable Manager injection icin kullanir). Bos = injection yok.
    function injectPrefixByRule(pRuleName)
    {
        for (let i = 0; i < rulesModel.count; ++i)
        {
            let r = rulesModel.get(i);
            if (r.ruleName === pRuleName)
            {
                return (r.injectPrefix || "").trim();
            }
        }
        return "";
    }

    function variableNames(pRuleIndex)
    {
        let tNames = [];
        let tList = rulesModel.get(pRuleIndex).schemeVariables;
        for (let j = 0; j < tList.count; ++j)
        {
            if (isValueRow(tList.get(j)))
            {
                tNames.push(tList.get(j).varName);
            }
        }
        return tNames;
    }

    function makeSchemeRow(pKind, pType, pName, pSize, pGroupId)
    {
        return { rowKind: pKind, typeName: pType, varName: pName, byteSize: pSize, groupId: pGroupId };
    }

    function makeVarRow(pVar, pIndex, pGroupId)
    {
        let tType = (pVar.typeName in typeSizeMap || pVar.typeName === "reserved") ? pVar.typeName : "uint32";
        let tSize = (tType === "reserved") ? Math.max(1, parseInt(pVar.byteSize) || 1) : typeSizeMap[tType];
        let tName = (pVar.varName !== undefined) ? String(pVar.varName) : ((tType === "reserved") ? "" : ("var_" + (pIndex + 1)));
        return makeSchemeRow("var", tType, tName, tSize, pGroupId);
    }

    function isValueRow(pRow)
    {
        return pRow.rowKind !== "struct" && pRow.typeName !== "reserved";
    }

    function valueRowCount(pList)
    {
        let tCount = 0;
        for (let j = 0; j < pList.count; ++j)
        {
            if (isValueRow(pList.get(j)))
            {
                tCount++;
            }
        }
        return tCount;
    }

    function nextGroupId(pList)
    {
        let tMax = 0;
        for (let j = 0; j < pList.count; ++j)
        {
            tMax = Math.max(tMax, pList.get(j).groupId);
        }
        return tMax + 1;
    }

    function groupEnd(pList, pHeaderIndex)
    {
        let tGroupId = pList.get(pHeaderIndex).groupId;
        let k = pHeaderIndex + 1;
        while (k < pList.count && pList.get(k).rowKind !== "struct" && pList.get(k).groupId === tGroupId)
        {
            k++;
        }
        return k;
    }

    function headerIndexOf(pList, pRowIndex)
    {
        let tGroupId = pList.get(pRowIndex).groupId;
        for (let k = pRowIndex; k >= 0; --k)
        {
            let tRow = pList.get(k);
            if (tRow.rowKind === "struct" && tRow.groupId === tGroupId)
            {
                return k;
            }
        }
        return -1;
    }

    function structFields(pList, pHeaderIndex)
    {
        let tFields = [];
        let tEnd = groupEnd(pList, pHeaderIndex);
        for (let k = pHeaderIndex + 1; k < tEnd; ++k)
        {
            let tRow = pList.get(k);
            tFields.push({ typeName: tRow.typeName, varName: tRow.varName, byteSize: tRow.byteSize });
        }
        return tFields;
    }

    function structBytes(pList, pHeaderIndex)
    {
        let tTotal = 0;
        let tEnd = groupEnd(pList, pHeaderIndex);
        for (let k = pHeaderIndex + 1; k < tEnd; ++k)
        {
            tTotal += pList.get(k).byteSize;
        }
        return tTotal;
    }

    function rowOffset(pList, pRowIndex)
    {
        let tOffset = 0;
        for (let k = 0; k < pRowIndex; ++k)
        {
            if (pList.get(k).rowKind !== "struct")
            {
                tOffset += pList.get(k).byteSize;
            }
        }
        return tOffset;
    }

    function valueIndexOf(pList, pRowIndex)
    {
        if (!isValueRow(pList.get(pRowIndex)))
        {
            return -1;
        }
        let tIndex = 0;
        for (let k = 0; k < pRowIndex; ++k)
        {
            if (isValueRow(pList.get(k)))
            {
                tIndex++;
            }
        }
        return tIndex;
    }

    function isGroupTail(pList, pRowIndex)
    {
        let tRow = pList.get(pRowIndex);
        if (tRow.groupId === 0)
        {
            return false;
        }
        if (pRowIndex + 1 >= pList.count)
        {
            return true;
        }
        let tNext = pList.get(pRowIndex + 1);
        return tNext.rowKind === "struct" || tNext.groupId !== tRow.groupId;
    }

    function uniqueStructName(pList)
    {
        let tNumber = 1;
        let tUsed = {};
        for (let j = 0; j < pList.count; ++j)
        {
            if (pList.get(j).rowKind === "struct")
            {
                tUsed[pList.get(j).varName] = true;
            }
        }
        while (tUsed["Struct_" + tNumber])
        {
            tNumber++;
        }
        return "Struct_" + tNumber;
    }

    function addStruct(pList, pName, pFields)
    {
        let tGroupId = nextGroupId(pList);
        pList.append(makeSchemeRow("struct", "", pName, 0, tGroupId));
        for (let k = 0; k < pFields.length; ++k)
        {
            pList.append(makeVarRow(pFields[k], k, tGroupId));
        }
        root.rulesModified();
    }

    function addVarToStruct(pList, pHeaderIndex)
    {
        let tGroupId = pList.get(pHeaderIndex).groupId;
        let tEnd = groupEnd(pList, pHeaderIndex);
        pList.insert(tEnd, makeSchemeRow("var", "uint32", "var_" + (tEnd - pHeaderIndex), 4, tGroupId));
        root.rulesModified();
    }

    function removeStruct(pList, pHeaderIndex)
    {
        let tEnd = groupEnd(pList, pHeaderIndex);
        pList.remove(pHeaderIndex, tEnd - pHeaderIndex);
        root.rulesModified();
    }

    function saveStruct(pList, pHeaderIndex)
    {
        let tName = String(pList.get(pHeaderIndex).varName).trim();
        if (tName === "")
        {
            root.notifyRequested(qsTr("Give the struct a name before saving it."), true);
            return;
        }
        let tStruct = { structName: tName, fields: structFields(pList, pHeaderIndex) };
        let tDoSave = function()
        {
            let tOk = ruleManager.saveStructToLibrary(tStruct);
            root.notifyRequested(tOk ? qsTr("Struct '%1' saved.").arg(tName)
                                     : qsTr("Could not save struct '%1'.").arg(tName), !tOk);
        };
        if (ruleManager.structExists(tName))
        {
            confirmDialog.ask(qsTr("Overwrite Struct"),
                              qsTr("A saved struct named '%1' already exists. Overwrite it?\n\nRules that already use this struct are not changed.").arg(tName),
                              qsTr("Overwrite"), tDoSave);
        }
        else
        {
            tDoSave();
        }
    }

    function endpointText(pIp, pPort)
    {
        let tIp = (pIp === "*" || pIp === "") ? qsTr("any") : pIp;
        let tPort = (pPort === "*" || pPort === "") ? qsTr("any") : pPort;
        return tIp + " : " + tPort;
    }
    function protocolText(pAllowUdp, pAllowTcp)
    {
        if (pAllowUdp !== false && pAllowTcp !== false) return "UDP + TCP";
        return (pAllowUdp !== false) ? "UDP" : "TCP";
    }

        function updateInjectionWatch()
        {
            let tList = [];
            for (let i = 0; i < rulesModel.count; ++i)
            {
                let r = rulesModel.get(i);
                let tPrefix = (r.injectPrefix || "").trim();
                if (tPrefix !== "")
                {
                    tList.push({ prefix: tPrefix, count: valueRowCount(r.schemeVariables) });
                }
            }
            injection.setWatchList(tList);
        }

    function validateRules()
    {
        let activeCount = 0;
        for (let i = 0; i < rulesModel.count; ++i)
        {
            let r = rulesModel.get(i);
            if (!r.isActive) continue;
            activeCount++;

            if (r.srcIp.trim() === "" || r.destIp.trim() === "" || r.srcPort.trim() === "" || r.destPort.trim() === "")
            {
                return "Rule #" + (i+1) + " has empty IP/Port fields. Use '*' for any.";
            }

            if (r.allowUdp === false && r.allowTcp === false)
            {
                return "Rule #" + (i+1) + " has both UDP and TCP disabled.";
            }

            for (let j = 0; j < r.schemeVariables.count; ++j)
            {
                let tRow = r.schemeVariables.get(j);
                if (tRow.rowKind === "struct" && String(tRow.varName).trim() === "")
                {
                    return "Rule #" + (i+1) + " has a struct without a name.";
                }
            }

            if (r.isFixedLength !== false)
            {
                let totalBytes = 0;
                for (let j = 0; j < r.schemeVariables.count; ++j)
                {
                    totalBytes += r.schemeVariables.get(j).byteSize;
                }
                if (r.expectedSize > 0 && totalBytes !== r.expectedSize)
                {
                    return "Rule #" + (i+1) + " scheme size (" + totalBytes + "B) mismatches Expected Size (" + r.expectedSize + "B).";
                }
            }
        }
        if (activeCount === 0)
        {
            return "Please enable at least one rule to start capturing.";
        }
        return "";
    }

    function updateActiveCount()
    {
        let count = 0
        for (let i = 0; i < rulesModel.count; ++i)
        {
            if (rulesModel.get(i).isActive)
            {
                count++
            }
        }
        activeRuleCount = count
    }

    function exportRulesToJson()
    {
        let tJsonArray = [];
        for (let i = 0; i < rulesModel.count; ++i)
        {
            let tRule = rulesModel.get(i);

            let tSchemeArray = [];
            let tList = tRule.schemeVariables;
            for (let j = 0; j < tList.count; ++j)
            {
                let tVar = tList.get(j);
                if (tVar.rowKind === "struct")
                {
                    tSchemeArray.push({
                        kind: "struct",
                        structName: tVar.varName,
                        fields: structFields(tList, j)
                    });
                    j = groupEnd(tList, j) - 1;
                    continue;
                }
                tSchemeArray.push({
                    typeName: tVar.typeName,
                    varName: tVar.varName,
                    byteSize: tVar.byteSize
                });
            }

            tJsonArray.push({
                ruleName: tRule.ruleName,
                isActive: tRule.isActive,
                isFixedLength: (tRule.isFixedLength !== undefined) ? tRule.isFixedLength : true,
                isLittleEndian: (tRule.isLittleEndian !== undefined) ? tRule.isLittleEndian : true,
                allowUdp: (tRule.allowUdp !== undefined) ? tRule.allowUdp : true,
                allowTcp: (tRule.allowTcp !== undefined) ? tRule.allowTcp : true,
                srcIp: tRule.srcIp,
                destIp: tRule.destIp,
                srcPort: tRule.srcPort,
                destPort: tRule.destPort,
                expectedSize: tRule.expectedSize,
                injectPrefix: tRule.injectPrefix || "",
                schemeVariables: tSchemeArray
            });
        }
        return tJsonArray;
    }

    readonly property var typeSizeMap:
    {
        "int8": 1, "uint8": 1,
        "int16": 2, "uint16": 2,
        "int32": 4, "uint32": 4,
        "float": 4,
        "double": 8,
        "bool": 1
    }
    readonly property var typeNames: ["int8", "uint8", "int16", "uint16", "int32", "uint32", "float", "double", "bool", "reserved"]

    function makeRule(src)
    {
        src = src || {};
        let tVars = [];
        let tSrcVars = src.schemeVariables || [];
        let tGroupId = 0;
        for (let j = 0; j < tSrcVars.length; ++j)
        {
            let v = tSrcVars[j];
            if (v.kind === "struct")
            {
                tGroupId++;
                let tStructName = (v.structName !== undefined) ? String(v.structName) : ("Struct_" + tGroupId);
                tVars.push(makeSchemeRow("struct", "", tStructName, 0, tGroupId));
                let tFields = v.fields || [];
                for (let k = 0; k < tFields.length; ++k)
                {
                    tVars.push(makeVarRow(tFields[k], k, tGroupId));
                }
                continue;
            }
            tVars.push(makeVarRow(v, j, 0));
        }

        let tAllowUdp = (src.allowUdp !== undefined) ? !!src.allowUdp : true;
        let tAllowTcp = (src.allowTcp !== undefined) ? !!src.allowTcp : true;
        if (!tAllowUdp && !tAllowTcp)
        {
            tAllowUdp = true;
            tAllowTcp = true;
        }

        return {
            ruleName: (src.ruleName !== undefined) ? String(src.ruleName) : ("Rule_" + (rulesModel.count + 1)),
            isActive: (src.isActive !== undefined) ? !!src.isActive : true,
            isFixedLength: (src.isFixedLength !== undefined) ? !!src.isFixedLength : true,
            isLittleEndian: (src.isLittleEndian !== undefined) ? !!src.isLittleEndian : true,
            allowUdp: tAllowUdp,
            allowTcp: tAllowTcp,
            srcIp: (src.srcIp !== undefined) ? String(src.srcIp) : "",
            destIp: (src.destIp !== undefined) ? String(src.destIp) : "",
            srcPort: (src.srcPort !== undefined) ? String(src.srcPort) : "",
            destPort: (src.destPort !== undefined) ? String(src.destPort) : "",
            expectedSize: (src.expectedSize !== undefined) ? (parseInt(src.expectedSize) || 0) : 0,
            injectPrefix: (src.injectPrefix !== undefined) ? String(src.injectPrefix).trim() : "",
            schemeVariables: tVars
        };
    }

    // AppData/PacketSniffer/rules.json
    function saveRulesNow()
    {
        saveTimer.stop();
        if(!root.developerMode)
        {
            return;
        }

        ruleManager.saveRules(exportRulesToJson());
    }

    // Kural dosyasi degisince (File > Rules File) kurallari bastan yukle
    function reloadRules()
    {
        saveTimer.stop();
        rulesModel.clear();
        let tSaved = ruleManager.loadSavedRules();
        for (let i = 0; i < tSaved.length; ++i)
        {
            rulesModel.append(makeRule(tSaved[i]));
        }
        updateActiveCount();
        updateInjectionWatch();
    }

    Timer
    {
        id: saveTimer
        interval: 400
        repeat: false
        onTriggered: root.saveRulesNow()
    }

    onRulesModified:
    {
        root.schemeRevision++;
        saveTimer.restart();
        updateInjectionWatch();
    }

    Component.onCompleted:
    {
        let tSaved = ruleManager.loadSavedRules();
        for (let i = 0; i < tSaved.length; ++i)
        {
            rulesModel.append(makeRule(tSaved[i]));
        }
        updateActiveCount();
        updateInjectionWatch();
    }

    ListModel
    {
        id: rulesModel
    }

    ConfirmDialog
    {
        id: confirmDialog
    }
    StructLibraryDialog
    {
        id: structLibraryDialog
        onNotifyRequested: (message, isError) => root.notifyRequested(message, isError)
    }

    component MenuGroupSeparator: MenuSeparator
    {
        readonly property bool isGroupSeparator: true
        implicitHeight: visible ? 7 : 0
        height: visible ? implicitHeight : 0
        topPadding: 3
        bottomPadding: 3
        contentItem: Rectangle
        {
            implicitHeight: 1
            color: "#45475a"
        }
    }

    component SchemeIconButton: Button
    {
        id: sBtn
        property color accent: "#f38ba8"
        Layout.preferredWidth: 24
        Layout.preferredHeight: 24
        ToolTip.visible: hovered && ToolTip.text !== ""
        ToolTip.delay: 400
        contentItem: Text
        {
            text: sBtn.text
            color: sBtn.accent
            font.bold: true
            font.pixelSize: 10
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle
        {
            color: sBtn.hovered ? "#313244" : "#11111b"
            radius: 4
            border.color: "#45475a"
        }
    }

    component ProtoToggle: Rectangle
    {
        id: pToggle
        property string label: ""
        property bool checked: true
        property color accent: "#89b4fa"
        property color fill: "#1b2a3a"
        signal clicked()

        implicitWidth: 44
        implicitHeight: 22
        radius: 4
        color: checked ? fill : (pMouse.containsMouse ? "#1e1e2e" : "#11111b")
        border.color: checked ? accent : (pMouse.containsMouse ? "#6c7086" : "#45475a")
        border.width: 1
        Behavior on color { ColorAnimation { duration: 120 } }

        Text
        {
            anchors.centerIn: parent
            text: pToggle.label
            color: pToggle.checked ? pToggle.accent : "#6c7086"
            font.bold: true
            font.pixelSize: 10
        }
        MouseArea
        {
            id: pMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pToggle.clicked()
        }
    }

    // Kullanici kartindaki kucuk hap buton (sadece yazisi kadar genis)
    component UserCardButton: Button
    {
        id: ucBtn
        property color accent: "#89b4fa"
        Layout.preferredHeight: 24
        leftPadding: 10
        rig