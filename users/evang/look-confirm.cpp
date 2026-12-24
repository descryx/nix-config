#include <QApplication>
#include <QAbstractButton>
#include <QMessageBox>

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    QApplication::setApplicationName(QStringLiteral("OpenCode"));

    QMessageBox box;
    box.setIcon(QMessageBox::Question);
    box.setWindowTitle(QStringLiteral("OpenCode"));
    box.setTextFormat(Qt::PlainText);
    box.setText(QStringLiteral(
        "Darf der Helfer deinen Bildschirm kurz ansehen, um dir zu helfen?"));
    box.setStandardButtons(QMessageBox::Yes | QMessageBox::No);

    QAbstractButton *yes = box.button(QMessageBox::Yes);
    QAbstractButton *no = box.button(QMessageBox::No);
    if (yes) {
        yes->setText(QStringLiteral("Ja"));
    }
    if (no) {
        no->setText(QStringLiteral("Nein"));
    }

    box.setDefaultButton(QMessageBox::No);
    box.setEscapeButton(QMessageBox::No);
    box.exec();

    return box.clickedButton() == yes ? 0 : 1;
}
