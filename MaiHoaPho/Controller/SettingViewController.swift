//
//  SettingViewController.swift
//  MaiHoaPho
//
//  Created by ngoctam on 9/30/18.
//  Copyright © 2018 ngoctam. All rights reserved.
//
//  Settings screen rebuilt as a native grouped table (iOS Settings style).
//  The old storyboard controls are removed at runtime; their outlets/actions
//  are kept only so the existing storyboard connections stay valid.
//

import UIKit

class SettingViewController: UIViewController {

    // MARK: - Legacy storyboard outlets/actions (do not remove - storyboard is still connected to them)
    @IBOutlet weak var FilePickerCtl: UIPickerView!
    @IBOutlet weak var GamePickerCtl: UIPickerView!
    @IBOutlet weak var AudioSettingSegCtl: UISegmentedControl!
    @IBOutlet weak var MusicRepeatSegCtl: UISegmentedControl!

    @IBAction func AudioChange(_ sender: Any) { }
    @IBAction func MusicRepeatChange(_ sender: Any) { }

    // MARK: - New UI
    private enum Section: Int {
        case pro = 0
        case audio
        case music
        case book
        case about

        static let count = 5
    }

    private let cellId = "SettingCell"
    private var tableView: UITableView!
    private let audioSwitch  = UISwitch()
    private let repeatSwitch = UISwitch()

    // The two switch rows use their own cells, never taken from the reuse queue.
    // A shared UISwitch put as accessoryView of reusable cells can be pulled out
    // of its row when another cell is reloaded/reused, and the row stops responding.
    private lazy var audioCell: UITableViewCell = makeSwitchCell(title: "Phát nhạc nền",
                                                                 icon: "speaker.2.fill",
                                                                 color: .systemPink,
                                                                 control: audioSwitch)
    private lazy var repeatCell: UITableViewCell = makeSwitchCell(title: "Lặp lại bài nhạc",
                                                                  icon: "repeat",
                                                                  color: .systemOrange,
                                                                  control: repeatSwitch)

    override func viewDidLoad() {
        super.viewDidLoad()

        title = "Cài đặt"

        removeLegacyControls()
        setupTableView()

        NotificationCenter.default.addObserver(self,
                                               selector: #selector(proStatusChanged),
                                               name: .proStatusDidChange,
                                               object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func proStatusChanged() {
        tableView.reloadSections(IndexSet(integer: Section.pro.rawValue), with: .automatic)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)

        let appDelegate = UIApplication.shared.delegate as! AppDelegate
        appDelegate.saveSetting()
    }

    // MARK: - Setup
    private func removeLegacyControls() {
        // Detach pickers first so they never call back into this controller
        FilePickerCtl?.delegate   = nil
        FilePickerCtl?.dataSource = nil
        GamePickerCtl?.delegate   = nil
        GamePickerCtl?.dataSource = nil

        view.subviews.forEach { $0.removeFromSuperview() }
    }

    private func setupTableView() {
        let style: UITableView.Style
        if #available(iOS 13.0, *) {
            style = .insetGrouped
        } else {
            style = .grouped
        }

        tableView = UITableView(frame: view.bounds, style: style)
        tableView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        tableView.dataSource = self
        tableView.delegate   = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: cellId)
        tableView.rowHeight  = 48
        view.addSubview(tableView)

        if #available(iOS 13.0, *) {
            view.backgroundColor = .systemGroupedBackground
        } else {
            view.backgroundColor = .groupTableViewBackground
        }

        audioSwitch.isOn = GameSetting.AudioOn
        audioSwitch.addTarget(self, action: #selector(audioSwitchChanged(_:)), for: .valueChanged)

        repeatSwitch.isOn = GameSetting.MusicRepeat
        repeatSwitch.isEnabled = GameSetting.AudioOn
        repeatSwitch.addTarget(self, action: #selector(repeatSwitchChanged(_:)), for: .valueChanged)
    }

    // MARK: - Actions
    @objc private func audioSwitchChanged(_ sender: UISwitch) {
        GameSetting.AudioOn = sender.isOn
        repeatSwitch.isEnabled = sender.isOn

        // Dim / undim dependent rows. The switch cells are updated in place (no reload),
        // only the music list (plain reusable cells) is reloaded.
        repeatCell.textLabel?.isEnabled = sender.isOn
        tableView.reloadSections(IndexSet(integer: Section.music.rawValue), with: .none)
    }

    @objc private func repeatSwitchChanged(_ sender: UISwitch) {
        GameSetting.MusicRepeat = sender.isOn
    }

    private func restorePurchases() {
        Task { @MainActor in
            do {
                try await StoreManager.shared.restore()
                let message = StoreManager.isPro
                    ? "MaiHoaPho Pro đã được kích hoạt lại."
                    : "Apple ID này chưa mua MaiHoaPho Pro."
                self.showAlert(title: "Khôi phục giao dịch", message: message)
            } catch {
                self.showAlert(title: "Không khôi phục được", message: error.localizedDescription)
            }
        }
    }

    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))
        present(alert, animated: true, completion: nil)
    }

    // MARK: - Helpers
    private func makeSwitchCell(title: String, icon name: String, color: UIColor, control: UISwitch) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.textLabel?.text  = title
        cell.imageView?.image = icon(name, color: color)
        cell.accessoryView    = control
        cell.selectionStyle   = .none
        return cell
    }

    private func icon(_ systemName: String, color: UIColor) -> UIImage? {
        if #available(iOS 13.0, *) {
            let config = UIImage.SymbolConfiguration(pointSize: 17, weight: .medium)
            return UIImage(systemName: systemName, withConfiguration: config)?
                .withTintColor(color, renderingMode: .alwaysOriginal)
        }
        return nil
    }

    private var appVersion: String {
        let info    = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "-"
        let build   = info?["CFBundleVersion"] as? String ?? "-"
        return "\(version) (\(build))"
    }
}

// MARK: - UITableViewDataSource
extension SettingViewController: UITableViewDataSource {

    func numberOfSections(in tableView: UITableView) -> Int {
        return Section.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .pro?:   return StoreManager.isPro ? 1 : 2
        case .audio?: return 2
        case .music?: return GameSetting.FileCaption.count
        case .book?:  return GameSetting.GameCaption.count
        case .about?: return 1
        default:      return 0
        }
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .pro?:   return "MaiHoaPho Pro"
        case .audio?: return "Âm thanh"
        case .music?: return "Bài nhạc nền"
        case .book?:  return "Sách cờ"
        case .about?: return "Thông tin"
        default:      return nil
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let audioOn = GameSetting.AudioOn

        // Version row needs a right-side detail label -> .value1 style
        if Section(rawValue: indexPath.section) == .about {
            let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
            cell.textLabel?.text       = "Phiên bản"
            cell.detailTextLabel?.text = appVersion
            cell.imageView?.image      = icon("info.circle.fill", color: .gray)
            cell.selectionStyle        = .none
            return cell
        }

        // Switch rows: dedicated cells (see audioCell / repeatCell)
        if Section(rawValue: indexPath.section) == .audio {
            if indexPath.row == 0 {
                return audioCell
            }
            repeatCell.textLabel?.isEnabled = audioOn
            return repeatCell
        }

        let cell = tableView.dequeueReusableCell(withIdentifier: cellId, for: indexPath)

        // Reset reused cell state
        cell.accessoryView  = nil
        cell.accessoryType  = .none
        cell.selectionStyle = .default
        cell.textLabel?.isEnabled = true
        cell.imageView?.image = nil

        switch Section(rawValue: indexPath.section) {
        case .pro?:
            if StoreManager.isPro {
                cell.textLabel?.text  = "Đã kích hoạt Pro"
                cell.imageView?.image = icon("crown.fill", color: .systemOrange)
                cell.accessoryType    = .checkmark
                cell.selectionStyle   = .none
            } else if indexPath.row == 0 {
                cell.textLabel?.text  = "Nâng cấp Pro"
                cell.imageView?.image = icon("crown.fill", color: .systemOrange)
                cell.accessoryType    = .disclosureIndicator
            } else {
                cell.textLabel?.text  = "Khôi phục giao dịch"
                cell.imageView?.image = icon("arrow.clockwise", color: .systemGray)
            }

        case .music?:
            cell.textLabel?.text  = GameSetting.FileCaption[indexPath.row]
            cell.imageView?.image = icon("music.note", color: .systemPurple)
            cell.accessoryType    = (indexPath.row == GameSetting.FileIndexSelected) ? .checkmark : .none
            cell.textLabel?.isEnabled = audioOn

        case .book?:
            cell.textLabel?.text  = GameSetting.GameCaption[indexPath.row]
            cell.imageView?.image = icon("book.fill", color: .systemBlue)
            cell.accessoryType    = (indexPath.row == GameSetting.GameIndexSelected) ? .checkmark : .none

        default:
            break
        }

        return cell
    }
}

// MARK: - UITableViewDelegate
extension SettingViewController: UITableViewDelegate {

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        switch Section(rawValue: indexPath.section) {
        case .pro?:
            guard !StoreManager.isPro else { return }
            if indexPath.row == 0 {
                ProViewController.present(from: self)
            } else {
                restorePurchases()
            }

        case .music?:
            guard GameSetting.AudioOn else { return }
            GameSetting.FileIndexSelected = indexPath.row
            tableView.reloadSections(IndexSet(integer: indexPath.section), with: .none)

        case .book?:
            GameSetting.GameIndexSelected = indexPath.row
            tableView.reloadSections(IndexSet(integer: indexPath.section), with: .none)

        default:
            break
        }
    }
}
