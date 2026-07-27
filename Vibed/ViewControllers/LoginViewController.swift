//
//  LoginViewController.swift
//  Vibed
//
//  Created by Глеб Чубаров on 20.05.2025.
//

import UIKit

struct API {
    static let baseURL = Config.baseURL

    static func postInitConnect(publicKey: String, completion: @escaping (String?) -> Void) {
        let url = URL(string: "\(baseURL)/auth/init-connect/")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        let body = ["public_key": publicKey]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        URLSession.shared.dataTask(with: request) { data, _, _ in
            if let data = data,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let message = json["message"] as? String {
                completion(message)
            } else {
                completion(nil)
            }
        }.resume()
    }

    static func postVerifySignature(publicKey: String, signature: String, completion: @escaping (String?) -> Void) {
        let url = URL(string: "\(baseURL)/auth/verify-signature/")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        let body = ["public_key": publicKey, "signature": signature]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        URLSession.shared.dataTask(with: request) { data, _, _ in
            if let data = data,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let token = json["access"] as? String {
                completion(token)
            } else {
                completion(nil)
            }
        }.resume()
    }
}


class LoginViewController: UIViewController {

    override func viewDidLoad() {
        super.viewDidLoad()

    
    }
    
    @IBAction func aboutButtonPressed(_ sender: Any) {
        let alert = UIAlertController(
                title: "About WEB3",
                message: """
                This app uses Web3 technology to ensure secure, decentralized authentication. 
                Instead of traditional logins, you connect with a crypto wallet to prove your identity. 
                Your wallet acts as your account, and your data stays under your control.

                Currently, only the Phantom wallet is supported. More wallet options may be added in future updates.
                """,
                preferredStyle: .alert
            )
            
            alert.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))
            
            self.present(alert, animated: true, completion: nil)
    }
    
    @IBAction func aboutVibedButtonPressed(_ sender: Any) {
        let alert = UIAlertController(
                title: "About Vibed",
                message: """
                Vibed is a music streaming app built around the ListenToEarn model — you earn tokens just by listening to music.

                The goal is to reward listeners and empower artists in a decentralized ecosystem. Upcoming features include subscriptions, artist NFTs, and exclusive tracks available only on Vibed.

                Join early and be part of the future of Web3 music.
                """,
                preferredStyle: .alert
            )
            
            alert.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))
            
            self.present(alert, animated: true, completion: nil)
    }
    /*
    // MARK: - Navigation

    // In a storyboard-based application, you will often want to do a little preparation before navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        // Get the new view controller using segue.destination.
        // Pass the selected object to the new view controller.
    }
    */
  
    func switchToMainStoryboard() {
        
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        let viewController = storyboard.instantiateViewController(withIdentifier: "TabBar")

        DispatchQueue.main.async {
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let window = windowScene.windows.first {
                
                window.rootViewController = viewController
                window.makeKeyAndVisible()
                
                let transition = CATransition()
                transition.type = .fade
                transition.duration = 0.3
                window.layer.add(transition, forKey: kCATransition)
            }
        }

    }
    
    
    @IBAction func loginButtonPressed(_ sender: Any) {
        PhantomAuthManager.shared.startLogin { publicKey in
            print("🔑 Got public key:", publicKey)

            // 1. Инициализируем connect на бэкенде
            API.postInitConnect(publicKey: publicKey) { messageToSign in
                guard let messageToSign = messageToSign else {
                    print("❌ Failed to get message from backend")
                    return
                }

                // 2. Подписываем сообщение
                PhantomAuthManager.shared.startSignMessage(message: messageToSign) { signature in
                    print("✍️ Got signature:", signature)

                    // 3. Отправляем подпись на сервер
                    API.postVerifySignature(publicKey: publicKey, signature: signature) { jwt in
                        if let jwt = jwt {
                            
                            UserDefaults.standard.set(publicKey, forKey: "publicKey")
                            UserDefaults.standard.synchronize()
                            
                            self.switchToMainStoryboard()
                            print("✅ Got JWT:", jwt)
                            // Можно сохранить в Keychain или UserDefaults
                        } else {
                            print("❌ Failed to verify signature")
                        }
                    }
                }
            }
        }
    }
    
}
