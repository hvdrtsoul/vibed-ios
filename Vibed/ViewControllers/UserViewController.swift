//
//  UserViewController.swift
//  Vibed
//
//  Created by Глеб Чубаров on 21.05.2025.
//

import UIKit

class UserViewController: UIViewController {

    @IBOutlet weak var tokenBalance: UILabel!
    @IBOutlet weak var walletAddress: UILabel!
    
    override func viewDidAppear(_ animated: Bool) {
        if let publicKey = UserDefaults.standard.string(forKey: "publicKey") {
            fetchTokenBalance(publicKey: publicKey)
        }
    }
    override func viewDidLoad() {
        super.viewDidLoad()

        // Получаем publicKey из UserDefaults
                if let publicKey = UserDefaults.standard.string(forKey: "publicKey") {
                    walletAddress.text = publicKey
                    fetchTokenBalance(publicKey: publicKey)
                } else {
                    walletAddress.text = "Кошелек не найден"
                    tokenBalance.text = "-"
                }
    }
    

    /*
    // MARK: - Navigation

    // In a storyboard-based application, you will often want to do a little preparation before navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        // Get the new view controller using segue.destination.
        // Pass the selected object to the new view controller.
    }
    */
    
    func fetchTokenBalance(publicKey: String) {
            guard let url = URL(string: "\(Config.baseURL)/auth/balance/") else { return }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let body = ["publicKey": publicKey]
            request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])
            
            let task = URLSession.shared.dataTask(with: request) { data, response, error in
                guard error == nil,
                      let data = data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let balanceRaw = json["balance"] as? Double
                      else {
                    DispatchQueue.main.async {
                        self.tokenBalance.text = "Ошибка загрузки баланса"
                    }
                    return
                }
                
                // Делим баланс на 1_000_000_000 (9 знаков) для нормального отображения
                let balance = balanceRaw
                
                DispatchQueue.main.async {
                    self.tokenBalance.text = String(format: "%.4f", balance)
                }
            }
            task.resume()
        }

    @IBAction func logoutButtonPressed(_ sender: Any) {
        // Удаляем publicKey из UserDefaults
                UserDefaults.standard.removeObject(forKey: "publicKey")
                UserDefaults.standard.synchronize()
                
                // Переходим на сториборд Login
                let storyboard = UIStoryboard(name: "Login", bundle: nil)
                if let loginVC = storyboard.instantiateInitialViewController() {
                    if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                       let sceneDelegate = windowScene.delegate as? SceneDelegate,
                       let window = sceneDelegate.window {
                        window.rootViewController = loginVC
                        UIView.transition(with: window,
                                          duration: 0.5,
                                          options: [.transitionFlipFromLeft],
                                          animations: nil)
                    } else {
                        // fallback: present modally
                        self.present(loginVC, animated: true)
                    }
                }
    }
}
