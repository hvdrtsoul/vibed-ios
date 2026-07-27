//
//  PhantomAuthManager.swift
//  Vibed
//
//  Created by Глеб Чубаров on 20.05.2025.
//

import Foundation
import UIKit
import CryptoKit       // для Curve25519.KeyAgreement
import TweetNacl         // ваша библиотека с NaclBox API

// MARK: — Base58 + Base64 extensions

private let base58Alphabet = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"

extension Data {
    /// Кодирует Data в Base58
    func base58EncodedString() -> String {
        var bytes = [UInt8](self)
        var zeros = 0
        while zeros < bytes.count && bytes[zeros] == 0 { zeros += 1 }
        let size = bytes.count * 138 / 100 + 1
        var b58 = [UInt8](repeating: 0, count: size)
        for i in zeros..<bytes.count {
            var carry = Int(bytes[i])
            for j in (0..<size).reversed() {
                carry += 256 * Int(b58[j])
                b58[j] = UInt8(carry % 58)
                carry /= 58
            }
        }
        var result = String(repeating: "1", count: zeros)
        var idx = 0
        while idx < size && b58[idx] == 0 { idx += 1 }
        while idx < size {
            let char = base58Alphabet[base58Alphabet.index(base58Alphabet.startIndex, offsetBy: Int(b58[idx]))]
            result.append(char)
            idx += 1
        }
        return result
    }
}

extension String {
    /// Декодирует Base58 в Data
    func base58DecodedData() -> Data? {
        var bytes = [UInt8]()
        for c in self {
            guard let pos = base58Alphabet.firstIndex(of: c) else { return nil }
            let digit = UInt8(base58Alphabet.distance(from: base58Alphabet.startIndex, to: pos))
            bytes.append(digit)
        }
        var result = [UInt8]()
        for byte in bytes {
            var carry = Int(byte)
            for i in 0..<result.count {
                carry += Int(result[i]) * 58
                result[i] = UInt8(carry & 0xff)
                carry >>= 8
            }
            while carry > 0 {
                result.append(UInt8(carry & 0xff))
                carry >>= 8
            }
        }
        let zeroCount = prefix(while: { $0 == "1" }).count
        let leading = [UInt8](repeating: 0, count: zeroCount)
        return Data(leading + result.reversed())
    }
}


// MARK: — PhantomAuthManager

class PhantomAuthManager {
    
    private let keychainService = "com.vibed.phantom"
        private let keychainAccount = "dappSecretKey"

        private var dappKeyPair: Curve25519.KeyAgreement.PrivateKey

        private init() {
            // пытаемся загрузить ключ из Keychain
            if let raw = KeychainHelper.load(service: keychainService, account: keychainAccount) {
                // восстановить пару по секретному ключу
                dappKeyPair = try! Curve25519.KeyAgreement.PrivateKey(rawRepresentation: raw)
            } else {
                // генерируем новый и сохраняем
                let newKey = Curve25519.KeyAgreement.PrivateKey()
                let raw = newKey.rawRepresentation
                KeychainHelper.save(key: raw, service: keychainService, account: keychainAccount)
                dappKeyPair = newKey
            }
        }
    
    static let shared = PhantomAuthManager()
    private let redirectScheme = "vibed://auth"
    private let redirectSchemeSign = "vibed://authSign"
    private let cluster = "devnet"
    private let appURL = "\(Config.baseURL)/static/meta.json"

    private var completion: ((String) -> Void)?

    func startLogin(completion: @escaping (String) -> Void) {
        self.completion = completion
        let pub58 = dappKeyPair.publicKey.rawRepresentation.base58EncodedString()

        guard
            let encApp = appURL.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
            let encRedirect = redirectScheme.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)
        else {
            print("Invalid URL encoding")
            return
        }

        let link = "https://phantom.app/ul/v1/connect?app_url=\(encApp)&dapp_encryption_public_key=\(pub58)&redirect_link=\(encRedirect)&cluster=\(cluster)"
        guard let url = URL(string: link) else {
            print("Malformed Phantom URL")
            return
        }
        DispatchQueue.main.async {
            UIApplication.shared.open(url)
        }
    }

    func handleRedirect(url: URL) {
            print("Callback URL:", url)

            // 1) Разбор query вручную
            guard let rawQuery = url.query else {
                print("No query in URL")
                return
            }
            var params = [String:String]()
            rawQuery.split(separator: "&").forEach { pair in
                let kv = pair.split(separator: "=", maxSplits: 1)
                guard kv.count == 2 else { return }
                let key = String(kv[0])
                let val = String(kv[1]).removingPercentEncoding ?? String(kv[1])
                params[key] = val
            }

            guard
                let phantomPub58 = params["phantom_encryption_public_key"],
                let nonce58      = params["nonce"],
                let data58       = params["data"]
            else {
                print("Missing required fields")
                return
            }
            print("ℹ️ phantom_encryption_public_key length:", phantomPub58.count)
            UserDefaults.standard.set(phantomPub58, forKey: "phantom_encryption_public_key")
            print("ℹ️ nonce length:", nonce58.count)
            print("ℹ️ data length:", data58.count)

            // 3) Декодим Base58 → Data
            guard let theirPubRaw = phantomPub58.base58DecodedData() else {
                print("Base58 decode failed for phantom_encryption_public_key")
                return
            }
            guard let nonceData = nonce58.base58DecodedData() else {
                print("Base58 decode failed for nonce")
                return
            }
            guard let boxData = data58.base58DecodedData() else {
                print("Base58 decode failed for data")
                return
            }
            print("Decoded theirPubRaw bytes:", theirPubRaw.count)
            print("Decoded nonceData bytes:", nonceData.count)
            print("Decoded boxData bytes:", boxData.count)

            let mySecretKey = dappKeyPair.rawRepresentation
            print("ℹ️ mySecretKey bytes:", mySecretKey.count)

            do {
                let sharedKey = try NaclBox.before(publicKey: theirPubRaw, secretKey: mySecretKey)
                let clearData = try NaclBox.open(message: boxData,
                                                 nonce: nonceData,
                                                 publicKey: theirPubRaw,
                                                 secretKey: mySecretKey)

                print("Decryption OK, clearData bytes:", clearData.count)

                let obj = try JSONSerialization.jsonObject(with: clearData) as? [String:Any]
                guard let userPubKey = obj?["public_key"] as? String else {
                    print("public_key not found in decrypted JSON:", obj ?? [:])
                    return
                }
                guard let session = obj?["session"] as? String else {
                    print("session not found in decrypted JSON:", obj ?? [:])
                    return
                }

                print("Phantom login success! user public_key:", userPubKey)
                print("Phantom login success! user session:", session)
                UserDefaults.standard.set(userPubKey, forKey: "phantom_user_public_key")
                UserDefaults.standard.set(session, forKey: "phantom_session")
                completion?(userPubKey)

            } catch {
                print("Crypto error:", error)
            }
        }
    
    func startSignMessage(message: String, display: String = "utf8", completion: @escaping (String) -> Void) {
        self.completion = completion
        // 1) Достаём session
        guard let session = UserDefaults.standard.string(forKey: "phantom_user_session") else {
            print("❌ No session token — сначала выполните Connect")
            return
        }

        // 2) Генерируем новый nonce для шифрования запроса
        var nonceBytes = [UInt8](repeating: 0, count: 24)
        _ = SecRandomCopyBytes(kSecRandomDefault, nonceBytes.count, &nonceBytes)
        let nonceData = Data(nonceBytes)
        let nonce58 = nonceData.base58EncodedString()

        // 3) Формируем JSON payload
        // — message в Base58
        let message58 = Data(message.utf8).base58EncodedString()
        let payloadDict: [String:String] = [
            "message": message58,
            "session": session,
            "display": display
        ]
        guard let payloadJSON = try? JSONSerialization.data(withJSONObject: payloadDict) else {
            print("❌ Не удалось сериализовать payload JSON")
            return
        }

        // 4) Получаем Phantom publicKey для шифрования (сохранили при Connect)
        guard
            let theirPub58 = UserDefaults.standard.string(forKey: "phantom_encryption_public_key"),
            let theirPubRaw = theirPub58.base58DecodedData()
        else {
            print("❌ Нет сохранённого Phantom public key — Connect ещё не выполнен")
            return
        }

        // 5) Вычисляем sharedKey с помощью Curve25519
        let mySecretKey = dappKeyPair.rawRepresentation
        let sharedKey: Data
        do {
            sharedKey = try NaclBox.before(publicKey: theirPubRaw, secretKey: mySecretKey)
        } catch {
            print("❌ Не удалось вычислить sharedKey:", error)
            return
        }

        // 6) Шифруем payload через secretBox (xsalsa20-poly1305)
        let boxData: Data
        do {
            boxData = try NaclSecretBox.secretBox(message: payloadJSON, nonce: nonceData, key: sharedKey)
        } catch {
            print("❌ Шифрование payload не удалось:", error)
            return
        }
        let payload58 = boxData.base58EncodedString()

        // 7) Собираем final URL
        let myPub58 = dappKeyPair.publicKey.rawRepresentation.base58EncodedString()
        let encRedirect = redirectSchemeSign.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)!
        let urlString = """
        https://phantom.app/ul/v1/signMessage?dapp_encryption_public_key=\(myPub58)&nonce=\(nonce58)&redirect_link=\(encRedirect)&cluster=\(cluster)&payload=\(payload58)
        """
        print("🔗 signMessage URL:", urlString)

        // 8) Открываем Phantom
        UIApplication.shared.open(URL(string: urlString)!)
    }
    
    func handleSignCallback(url: URL) {
        print("🔗 SignMessage callback URL:", url)

            // 1) Ручной разбор query
            guard let rawQuery = url.query else {
                print("❌ No query in URL")
                return
            }
            var params = [String:String]()
            rawQuery.split(separator: "&").forEach { pair in
                let kv = pair.split(separator: "=", maxSplits: 1)
                guard kv.count == 2 else { return }
                let key = String(kv[0])
                let val = String(kv[1]).removingPercentEncoding ?? String(kv[1])
                params[key] = val
            }

            // 2) Извлекаем Base58-поля nonce и data
            guard
                let nonce58 = params["nonce"],
                let data58  = params["data"]
            else {
                print("❌ Missing nonce or data in callback")
                return
            }
            print("ℹ️ nonce length:", nonce58.count)
            print("ℹ️ data length:", data58.count)

            // 3) Декодируем Base58 → Data
            guard let nonceData = nonce58.base58DecodedData() else {
                print("❌ Failed to Base58-decode nonce")
                return
            }
            guard let boxData   = data58.base58DecodedData() else {
                print("❌ Failed to Base58-decode data")
                return
            }
            print("✅ Decoded nonceData bytes:", nonceData.count)
            print("✅ Decoded boxData bytes:", boxData.count)

            // 4) Получаем Phantom publicKey и DApp secretKey для sharedKey
            guard
                let theirPub58 = UserDefaults.standard.string(forKey: "phantom_encryption_public_key"),
                let theirPubRaw = theirPub58.base58DecodedData()
            else {
                print("❌ No saved Phantom public key")
                return
            }
            let mySecretKey = dappKeyPair.rawRepresentation

            // 5) Вычисляем sharedKey
            let sharedKey: Data
            do {
                sharedKey = try NaclBox.before(publicKey: theirPubRaw, secretKey: mySecretKey)
            } catch {
                print("❌ Failed to compute sharedKey:", error)
                return
            }

            // 6) Расшифровываем с помощью secretBox.open
            let clearData: Data
            do {
                clearData = try NaclSecretBox.open(box: boxData, nonce: nonceData, key: sharedKey)
            } catch {
                print("❌ Decryption failed:", error)
                return
            }
            print("✅ Decryption OK, clearData bytes:", clearData.count)

            // 7) Парсим JSON и извлекаем signature
            do {
                guard
                    let obj = try JSONSerialization.jsonObject(with: clearData) as? [String:Any],
                    let signature58 = obj["signature"] as? String
                else {
                    print("❌ signature not found in decrypted JSON")
                    return
                }

                print("🎉 Signature (base58):", signature58)
                completion?(signature58)
                // TODO: передать signature58 дальше через completion
                //signCompletion?( /* возможно publicKey? */ "", signature58)

            } catch {
                print("❌ JSON parse error:", error)
            }
        
    }
}
